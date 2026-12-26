"""Exercise login startup without launching agents or changing user sessions."""

import importlib.util
from pathlib import Path
import sys
from tempfile import TemporaryDirectory
import unittest
from unittest.mock import patch

spec = importlib.util.spec_from_file_location("herdr_start", sys.argv.pop(1))
startup = importlib.util.module_from_spec(spec)
spec.loader.exec_module(startup)
DIRECTORY = Path("/tmp/project with spaces/nixos")


class Session:
    def __init__(self, agents=(), panes=(), busy=False):
        self.agents = list(agents)
        self.panes = list(panes)
        self.busy = busy
        self.created = []
        self.started = []

    def api(self, *args):
        if args == ("agent", "list"):
            return {"agents": self.agents}
        if args == ("pane", "list"):
            return {"panes": self.panes}
        if args[:2] == ("pane", "process-info"):
            return {"process_info": {
                "shell_pid": 10,
                "foreground_processes": [{"pid": 11 if self.busy else 10}],
            }}
        if args[:2] == ("workspace", "create"):
            self.created.append(args)
            return {"root_pane": {"pane_id": "w2:p1"}}
        if args[:2] == ("agent", "start"):
            self.started.append(args)
            self.agents.append({"agent": "codex", "name": args[2], "cwd": str(DIRECTORY)})
            return {"agent": self.agents[-1]}
        raise AssertionError(f"Unexpected command: {args}")


class StartupTests(unittest.TestCase):
    def test_creates_only_one_agent_and_uses_an_explicit_directory(self):
        session = Session()
        startup.ensure_codex(session, DIRECTORY)
        startup.ensure_codex(session, DIRECTORY)
        self.assertEqual(len(session.created), 1)
        self.assertEqual(len(session.started), 1)
        self.assertEqual(session.created[0], (
            "workspace", "create", "--cwd", str(DIRECTORY),
            "--label", "nixos", "--no-focus",
        ))

    def test_restored_or_busy_codex_is_reused_without_sending_input(self):
        for state in ["idle", "working", "blocked", "unknown"]:
            with self.subTest(state=state):
                session = Session(agents=[{
                    "agent": "codex", "cwd": str(DIRECTORY),
                    "agent_status": state, "launch_pending": state == "unknown",
                }])
                startup.ensure_codex(session, DIRECTORY)
                self.assertEqual(session.created, [])
                self.assertEqual(session.started, [])

    def test_reuses_an_idle_shell_in_the_repository(self):
        session = Session(panes=[{"pane_id": "w1:p1", "cwd": str(DIRECTORY)}])
        startup.ensure_codex(session, DIRECTORY)
        self.assertEqual(session.created, [])
        args = session.started[0]
        self.assertEqual(args[args.index("--pane") + 1], "w1:p1")

    def test_keeps_other_work_and_home_shells_intact(self):
        session = Session(panes=[
            {"pane_id": "w1:p1", "cwd": str(DIRECTORY)},
            {"pane_id": "w1:p2", "cwd": "/home/example"},
        ], busy=True)
        startup.ensure_codex(session, DIRECTORY)
        self.assertEqual(len(session.created), 1)
        args = session.started[0]
        self.assertEqual(args[args.index("--pane") + 1], "w2:p1")
        self.assertEqual(session.panes[1]["cwd"], "/home/example")

    def test_name_collisions_do_not_retarget_another_agent(self):
        session = Session(agents=[{
            "agent": "codex", "name": "nixos", "cwd": "/tmp/another-project",
        }])
        startup.ensure_codex(session, DIRECTORY)
        self.assertEqual(session.started[0][2], "nixos-2")

    def test_restore_errors_do_not_create_replacement_workspaces(self):
        session = Session(panes=[{
            "pane_id": "w1:p1", "cwd": str(DIRECTORY), "restore_error": "shell unavailable",
        }])
        with self.assertRaisesRegex(RuntimeError, "shell unavailable"):
            startup.ensure_codex(session, DIRECTORY)
        self.assertEqual(session.created, [])

    def test_pending_shell_restoration_is_retried_without_creating_duplicates(self):
        session = Session(panes=[{"pane_id": "w1:p1", "cwd": str(DIRECTORY)}])
        original = session.api

        def api(*args):
            if args[:2] == ("pane", "process-info"):
                return {"process_info": {}}
            return original(*args)

        session.api = api
        with self.assertRaisesRegex(RuntimeError, "Waiting for the restored"):
            startup.ensure_codex(session, DIRECTORY)
        self.assertEqual(session.created, [])
        self.assertEqual(session.started, [])

    def test_existing_server_is_not_restarted(self):
        herdr = startup.Herdr("/bin/herdr")
        with patch.object(herdr, "api", side_effect=[
            {"sessions": [{"name": "default", "running": True}]}, {"workspaces": []},
        ]), patch.object(startup.subprocess, "Popen") as spawn:
            herdr.start_server()
            spawn.assert_not_called()

    def test_cold_login_starts_the_default_server(self):
        herdr = startup.Herdr("/bin/herdr")
        with patch.object(herdr, "api", side_effect=[
            {"sessions": [{"name": "default", "running": False}]}, {"workspaces": []},
        ]), patch.object(startup.subprocess, "Popen") as spawn:
            herdr.start_server()
            self.assertEqual(spawn.call_args.args[0], ["/bin/herdr", "--session", "default", "server"])


class TerminalWorkspaceTests(unittest.TestCase):
    def test_idle_workspace_is_reused_once_while_its_window_is_open(self):
        herdr = startup.Herdr("/bin/herdr")
        snapshot = {"snapshot": {
            "workspaces": [{"workspace_id": "w1", "tab_count": 1, "pane_count": 1}],
            "panes": [{"workspace_id": "w1", "pane_id": "w1:p1"}],
        }}
        idle = {"process_info": {"shell_pid": 10, "foreground_processes": [{"pid": 10}]}}
        created = {"workspace": {"workspace_id": "w2"}}
        with TemporaryDirectory() as directory, patch.object(
            herdr, "api", side_effect=[snapshot, idle, snapshot, created, snapshot, idle]
        ) as api, patch.object(Path, "read_text", return_value=""):
            runtime = Path(directory)
            workspace, first = startup.reserve_terminal_workspace(herdr, runtime)
            with first:
                self.assertEqual(workspace, "w1")
                workspace, second = startup.reserve_terminal_workspace(herdr, runtime)
                with second:
                    self.assertEqual(workspace, "w2")
            workspace, reopened = startup.reserve_terminal_workspace(herdr, runtime)
            with reopened:
                self.assertEqual(workspace, "w1")
            api.assert_any_call("workspace", "create", "--no-focus")

    def test_background_jobs_keep_a_workspace_occupied(self):
        herdr = startup.Herdr("/bin/herdr")
        snapshot = {"snapshot": {
            "workspaces": [{"workspace_id": "w1", "tab_count": 1, "pane_count": 1}],
            "panes": [{"workspace_id": "w1", "pane_id": "w1:p1"}],
        }}
        idle = {"process_info": {"shell_pid": 10, "foreground_processes": [{"pid": 10}]}}
        created = {"workspace": {"workspace_id": "w2"}}
        with TemporaryDirectory() as directory, patch.object(
            herdr, "api", side_effect=[snapshot, idle, created]
        ), patch.object(Path, "read_text", return_value="20"):
            workspace, claim = startup.reserve_terminal_workspace(herdr, Path(directory))
            with claim:
                self.assertEqual(workspace, "w2")


if __name__ == "__main__":
    unittest.main()

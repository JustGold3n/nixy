"""Prepare a Codex workspace or open a shell workspace in Herdr's default session."""

import fcntl
import json
import os
from pathlib import Path
import subprocess
import sys
import time


class Herdr:
    def __init__(self, binary):
        self.command = [binary, "--session", "default"]

    def api(self, *args):
        result = subprocess.run(
            [*self.command, *args], capture_output=True, text=True, timeout=40
        )
        if result.returncode:
            raise RuntimeError(result.stderr.strip() or result.stdout.strip())
        data = json.loads(result.stdout)
        if "error" in data:
            raise RuntimeError(str(data["error"]))
        return data.get("result", data)

    def start_server(self):
        sessions = self.api("session", "list", "--json")["sessions"]
        default = next(session for session in sessions if session["name"] == "default")
        if default.get("connection_error"):
            raise RuntimeError(default["connection_error"])
        if not default["running"]:
            # Herdr remains independent of the short-lived setup process.
            subprocess.Popen(
                [*self.command, "server"],
                stdin=subprocess.DEVNULL,
                stdout=subprocess.DEVNULL,
                start_new_session=True,
            )
        deadline = time.monotonic() + 30
        while True:
            try:
                self.api("workspace", "list")
                return
            except (RuntimeError, subprocess.TimeoutExpired):
                if time.monotonic() >= deadline:
                    raise
                time.sleep(0.25)


def at_directory(item, directory):
    cwd = item.get("foreground_cwd") or item.get("cwd")
    return bool(cwd) and Path(cwd).resolve() == directory


def ensure_codex(herdr, directory):
    agents = herdr.api("agent", "list")["agents"]
    # A restored or busy agent also counts; never send it input or restart it.
    if any(
        agent.get("agent") == "codex" and at_directory(agent, directory)
        for agent in agents
    ):
        return

    panes = herdr.api("pane", "list")["panes"]
    pane_id = None
    for pane in panes:
        if not at_directory(pane, directory):
            continue
        if pane.get("restore_error"):
            raise RuntimeError(pane["restore_error"])
        if pane.get("agent"):
            continue
        process = herdr.api("pane", "process-info", "--pane", pane["pane_id"])[
            "process_info"
        ]
        foreground = process.get("foreground_processes", [])
        if not foreground:
            raise RuntimeError("Waiting for the restored repository shell to start")
        if all(
            p["pid"] == process.get("shell_pid") for p in foreground
        ):
            pane_id = pane["pane_id"]
            break

    if pane_id is None:
        created = herdr.api(
            "workspace", "create", "--cwd", str(directory), "--label", "nixos", "--no-focus"
        )
        pane_id = created["root_pane"]["pane_id"]

    names = {agent.get("name") for agent in agents}
    name = "nixos"
    suffix = 2
    while name in names:
        name = f"nixos-{suffix}"
        suffix += 1
    herdr.api(
        "agent", "start", name, "--kind", "codex",
        "--pane", pane_id, "--timeout", "30000",
    )


def claim_workspace(runtime_directory, workspace_id):
    lock = (runtime_directory / f"herdr-terminal-{workspace_id}.lock").open("a")
    try:
        fcntl.flock(lock, fcntl.LOCK_EX | fcntl.LOCK_NB)
    except BlockingIOError:
        lock.close()
        return None
    return lock


def reserve_terminal_workspace(herdr, runtime_directory):
    snapshot = herdr.api("api", "snapshot")["snapshot"]
    panes = {pane["workspace_id"]: pane for pane in snapshot["panes"]}
    for workspace in snapshot["workspaces"]:
        if workspace["tab_count"] != 1 or workspace["pane_count"] != 1 or workspace.get("worktree"):
            continue
        workspace_id = workspace["workspace_id"]
        pane = panes.get(workspace_id)
        if pane is None or any(pane.get(field) for field in ("agent", "display_agent", "restore_error")):
            continue
        claim = claim_workspace(runtime_directory, workspace_id)
        if claim is None:
            continue
        try:
            process = herdr.api("pane", "process-info", "--pane", pane["pane_id"])["process_info"]
            shell_pid = process.get("shell_pid")
            foreground = process.get("foreground_processes", [])
            if shell_pid and foreground and all(p["pid"] == shell_pid for p in foreground):
                children = Path(f"/proc/{shell_pid}/task/{shell_pid}/children")
                if not children.read_text().strip():
                    return workspace_id, claim
        except (RuntimeError, OSError):
            # The pane can close while the launcher is inspecting it.
            pass
        claim.close()

    workspace_id = herdr.api("workspace", "create", "--no-focus")["workspace"]["workspace_id"]
    claim = claim_workspace(runtime_directory, workspace_id)
    if claim is None:
        raise RuntimeError(f"Herdr workspace {workspace_id} already has a window")
    return workspace_id, claim


def open_terminal(binary, command):
    runtime_directory = Path(os.environ["XDG_RUNTIME_DIR"])
    herdr = Herdr(binary)
    # Reserve the workspace before releasing the lock so concurrent Foot launches
    # cannot both select the same empty shell.
    with (runtime_directory / "herdr-terminal.lock").open("a") as lock:
        fcntl.flock(lock, fcntl.LOCK_EX)
        herdr.start_server()
        workspace_id, claim = reserve_terminal_workspace(herdr, runtime_directory)

    with claim:
        return subprocess.call(command, env={**os.environ, "HERDR_START_WORKSPACE": workspace_id})


def main():
    if sys.argv[1] == "--terminal":
        return open_terminal(sys.argv[2], sys.argv[3:])
    binary, workspace = sys.argv[1:]
    directory = Path(workspace).resolve(strict=True)
    lock_path = Path(os.environ["XDG_RUNTIME_DIR"]) / "herdr-codex-start.lock"
    with lock_path.open("w") as lock:
        fcntl.flock(lock, fcntl.LOCK_EX)
        # The installer merges its session hook with existing Codex hooks.
        codex_home = Path(os.environ.get("CODEX_HOME", str(Path.home() / ".codex")))
        codex_home.mkdir(exist_ok=True)
        subprocess.run([binary, "integration", "install", "codex"], check=True, timeout=15)
        herdr = Herdr(binary)
        herdr.start_server()
        ensure_codex(herdr, directory)


if __name__ == "__main__":
    sys.exit(main())

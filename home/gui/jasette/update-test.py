import copy
import fcntl
import importlib.util
import json
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch

spec = importlib.util.spec_from_file_location("updater", Path(__file__).with_name("update.py"))
updater = importlib.util.module_from_spec(spec)
spec.loader.exec_module(updater)
APP = "net.jasette.Jasette"
OLD = "a" * 64
NEW = "b" * 64
MANIFEST = {"id": APP, "finish-args": list(updater.PERMISSIONS), "modules": [
    {"name": "jasette", "sources": [{"url": "https://github.com/jguernon/jasette.git", "commit": "c" * 40}]}
]}


class Updates(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.addCleanup(self.tmp.cleanup)
        self.root = Path(self.tmp.name)
        self.config = dict(appId=APP, stateDirectory=str(self.root / "state"),
                           homeDirectory=str(self.root / "home"), baseline=str(self.root / "baseline"))
        self.release(self.root / "baseline", OLD)

    def release(self, path, commit):
        (path / "share/jasette").mkdir(parents=True)
        (path / "share/jasette/release.json").write_text(json.dumps({"flatpakCommit": commit}))

    def fake_run(self, *args, **kwargs):
        if args[:4] == ("flatpak", "info", "--user", "--show-origin"):
            return "jasette"
        if args[:4] == ("flatpak", "info", "--user", "--show-commit"):
            return OLD
        if args[:2] == ("flatpak", "remote-info"):
            return NEW
        if args[0] == "ostree":
            return json.dumps(MANIFEST)
        return ""

    def test_signed_manifest_still_rejects_added_permissions(self):
        self.assertEqual(updater.release_revision(MANIFEST, APP), "c" * 40)
        manifest = copy.deepcopy(MANIFEST)
        manifest["finish-args"].append("--filesystem=host")
        with self.assertRaises(ValueError):
            updater.release_revision(manifest, APP)

    def test_requires_exact_upstream_source_and_identity(self):
        for field, value in [("id", "other.application")]:
            manifest = copy.deepcopy(MANIFEST)
            manifest[field] = value
            with self.assertRaises(ValueError):
                updater.release_revision(manifest, APP)
        manifest = copy.deepcopy(MANIFEST)
        manifest["modules"][0]["sources"][0]["commit"] = "main"
        with self.assertRaises(ValueError):
            updater.release_revision(manifest, APP)

    def test_build_failure_never_deploys_and_is_not_rebuilt_hourly(self):
        with patch.object(updater, "run", side_effect=self.fake_run), \
             patch.object(updater, "build_release", side_effect=RuntimeError("patch no longer applies")) as build, \
             patch.object(updater, "deploy") as deploy, patch.object(updater, "notify"):
            with self.assertRaises(RuntimeError):
                updater.update(self.config)
            updater.update(self.config)
            build.assert_called_once()
            deploy.assert_not_called()

    def test_open_client_defers_deployment_until_lock_is_released(self):
        state = self.root / "state"
        state.mkdir()
        self.release(state / "staged", NEW)
        with patch.object(updater, "run", side_effect=self.fake_run), \
             patch.object(updater, "deploy") as deploy, patch.object(updater, "notify"), \
             (state / "deploy.lock").open("w") as lock:
            fcntl.flock(lock, fcntl.LOCK_SH)
            updater.update(self.config)
            deploy.assert_not_called()
            fcntl.flock(lock, fcntl.LOCK_UN)
            updater.update(self.config)
            deploy.assert_called_once()

    def test_failed_server_start_restores_private_data_and_old_versions(self):
        data = Path(self.config["homeDirectory"]) / ".var/app" / APP / "data/jasette"
        data.mkdir(parents=True)
        (data / "account").write_text("original session")
        state = Path(self.config["stateDirectory"])
        state.mkdir()

        def unhealthy(_):
            (data / "account").write_text("migrated session")
            (data / "new-database-wal").write_text("new version only")
            raise RuntimeError("server unhealthy")

        with patch.object(updater, "run", side_effect=self.fake_run) as commands, \
             patch.object(updater.subprocess, "run"), patch.object(updater, "wait_stopped"), \
             patch.object(updater, "healthy", side_effect=unhealthy):
            with self.assertRaises(RuntimeError):
                updater.deploy(self.config, self.root / "new", NEW, state)
            self.assertEqual((data / "account").read_text(), "original session")
            self.assertFalse((data / "new-database-wal").exists())
            self.assertTrue(any(f"--commit={OLD}" in call.args for call in commands.call_args_list))

    def test_nix_strings_cannot_interpolate_source_metadata(self):
        self.assertIn(r"\${", updater.nix_string("${builtins.abort}") )

    def test_running_server_prevents_database_backup(self):
        with patch.object(updater.socket, "create_connection"), patch.object(updater.time, "sleep"):
            with self.assertRaises(RuntimeError):
                updater.wait_stopped()

    def test_client_is_found_below_flatpak_sandbox_wrapper(self):
        files = {
            "/proc/123/comm": "bwrap\n", "/proc/123/task/123/children": "124 ",
            "/proc/124/comm": "jasette\n",
        }
        with patch.object(updater, "run", return_value=f"{APP}\t123"), \
             patch.object(Path, "read_text", autospec=True, side_effect=lambda path: files[str(path)]):
            self.assertTrue(updater.client_running(APP))

    def test_dependency_hash_is_taken_only_from_a_single_hash_mismatch(self):
        info = {"version": "1.0.6"}
        config = dict(self.config, stable="/nix/store/stable", unstable="/nix/store/unstable",
                      builder="/nix/store/builder", packageDirectory="/nix/store/package",
                      flatpak="/nix/store/flatpak", systemd="/nix/store/systemd")
        result = updater.subprocess.CompletedProcess([], 1, stdout="hash mismatch\n got: " + updater.FAKE_HASH)
        with patch.object(updater.subprocess, "run", return_value=result):
            self.assertEqual(updater.vendor_hash(config, info, "server.goModules"), updater.FAKE_HASH)
        result.stdout = "build failed without a hash mismatch"
        with patch.object(updater.subprocess, "run", return_value=result):
            with self.assertRaises(RuntimeError):
                updater.vendor_hash(config, info, "server.goModules")

    def test_release_build_pins_all_editing_bridges(self):
        source = self.root / "source"
        source.mkdir()
        (source / "Cargo.toml").write_text('[package]\nversion = "1.0.6"\n')
        state = self.root / "build-state"
        state.mkdir()
        targets = []

        def dependency_hash(config, info, target):
            targets.append(target)
            return "sha256-" + "B" * 43 + "="

        with patch.object(updater, "run", return_value=json.dumps({"storePath": str(source), "hash": updater.FAKE_HASH})), \
             patch.object(updater, "vendor_hash", side_effect=dependency_hash), \
             patch.object(updater, "expression", return_value="release") as expression, \
             patch.object(updater.subprocess, "run"):
            updater.build_release(self.config, MANIFEST, NEW, state)
        info = expression.call_args.args[1]
        self.assertEqual(set(info["bridgeVendorHashes"]), set(updater.EDITING_BRIDGES))
        self.assertEqual(targets, ["server.goModules", "desktopApp.cargoDeps"] + [
            f"bridges.packages.{name}.goModules" for name in updater.EDITING_BRIDGES
        ])
        self.assertNotIn(updater.FAKE_HASH, info["bridgeVendorHashes"].values())


if __name__ == "__main__":
    unittest.main()

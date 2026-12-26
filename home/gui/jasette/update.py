"""Build signed Jasette releases before changing the installed local setup."""

import fcntl
import hashlib
import json
import os
from pathlib import Path
import re
import shutil
import socket
import ssl
import subprocess
import sys
import time
import tomllib

PERMISSIONS = {
    "--share=network", "--socket=wayland", "--socket=fallback-x11", "--share=ipc",
    "--device=dri", "--socket=pulseaudio", "--filesystem=xdg-run/pipewire-0:ro",
    "--talk-name=org.freedesktop.Notifications", "--talk-name=org.mpris.MediaPlayer2.spotify",
}
FAKE_HASH = "sha256-AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA="
EDITING_BRIDGES = ("wa", "signal", "telegram", "meta", "ig", "discord")


def run(*args, **kwargs):
    return subprocess.check_output(args, text=True, stderr=subprocess.STDOUT, **kwargs).strip()


def notify(message):
    subprocess.run(["notify-send", "--app-name=Jasette", "Jasette updates", message], check=False)


def read_release(package):
    return json.loads((Path(package) / "share/jasette/release.json").read_text())


def client_running(app_id):
    for row in run("flatpak", "ps", "--columns=application,child-pid").splitlines():
        parts = row.split()
        if len(parts) == 2 and parts[0] == app_id and parts[1].isdigit():
            pending = [parts[1]]
            visited = set()
            while pending:
                pid = pending.pop()
                if pid in visited:
                    continue
                visited.add(pid)
                try:
                    if Path(f"/proc/{pid}/comm").read_text().strip() == "jasette":
                        return True
                    pending.extend(Path(f"/proc/{pid}/task/{pid}/children").read_text().split())
                except FileNotFoundError:
                    pass
    return False


def release_revision(manifest, app_id):
    if manifest.get("id", manifest.get("app-id")) != app_id:
        raise ValueError("Release manifest belongs to a different application")
    added = set(manifest.get("finish-args", [])) - PERMISSIONS
    if added:
        raise ValueError("Release requests new sandbox permissions; manual review required")
    desktop = next(m for m in manifest["modules"] if isinstance(m, dict) and m.get("name") == "jasette")
    source = next(s for s in desktop["sources"] if isinstance(s, dict) and s.get("url") == "https://github.com/jguernon/jasette.git")
    revision = source["commit"]
    if not re.fullmatch(r"[0-9a-f]{40}", revision):
        raise ValueError("Release does not pin an exact source revision")
    return revision


def nix_string(value):
    return json.dumps(str(value)).replace("${", r"\${")


def expression(config, info):
    return f'''let
      stable = import {nix_string(config["stable"])} {{}};
      unstable = import {nix_string(config["unstable"])} {{}};
    in import {nix_string(config["builder"])} {{
      lib = stable.lib; pkgs = stable; pkgs-unstable = unstable;
      homeDirectory = {nix_string(config["homeDirectory"])};
      packageDirectory = builtins.toPath {nix_string(config["packageDirectory"])};
      flatpak = builtins.storePath {nix_string(config["flatpak"])};
      systemd = builtins.storePath {nix_string(config["systemd"])};
      sourceInfo = builtins.fromJSON {nix_string(json.dumps(info))};
    }}'''


def vendor_hash(config, info, target):
    result = subprocess.run(["nix-build", "--no-out-link", "--expr", f"({expression(config, info)}).{target}"],
                            text=True, stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
    # Only the requested fixed-output vendor derivation has a placeholder hash.
    hashes = re.findall(r"got:\s*(sha256-[A-Za-z0-9+/]{43}=)", result.stdout)
    if result.returncode == 0 or len(hashes) != 1:
        raise RuntimeError("Could not determine dependency hash:\n" + result.stdout[-6000:])
    return hashes[0]


def build_release(config, manifest, commit, state):
    rev = release_revision(manifest, config["appId"])
    fetched = json.loads(run("nix", "store", "prefetch-file", "--json", "--unpack",
                             f"https://codeload.github.com/jguernon/jasette/tar.gz/{rev}"))
    version = tomllib.loads((Path(fetched["storePath"]) / "Cargo.toml").read_text())["package"]["version"]
    if not re.fullmatch(r"\d+\.\d+\.\d+(?:[-+][0-9A-Za-z.-]+)?", version):
        raise ValueError("Invalid release version")
    info = dict(version=version, rev=rev, hash=fetched["hash"], vendorHash=FAKE_HASH,
                cargoHash=FAKE_HASH, flatpakCommit=commit)
    info["vendorHash"] = vendor_hash(config, info, "server.goModules")
    info["cargoHash"] = vendor_hash(config, info, "desktopApp.cargoDeps")
    info["bridgeVendorHashes"] = {name: FAKE_HASH for name in EDITING_BRIDGES}
    for name in EDITING_BRIDGES:
        info["bridgeVendorHashes"][name] = vendor_hash(config, info, f"bridges.packages.{name}.goModules")
    with (state / "build.log").open("w") as log:
        subprocess.run(["nix-build", "--keep-failed", "--cores", "2", "--out-link", str(state / "staged"),
                        "--expr", expression(config, info)], check=True, stdout=log, stderr=subprocess.STDOUT)
    return (state / "staged").resolve()


def healthy(data):
    expected = json.loads((data / "reglages.json").read_text())["serveur"]["empreinte"]
    context = ssl.SSLContext(ssl.PROTOCOL_TLS_CLIENT)
    context.check_hostname = False
    context.verify_mode = ssl.CERT_NONE
    for _ in range(30):
        try:
            with socket.create_connection(("127.0.0.1", 47800), timeout=1) as tcp:
                with context.wrap_socket(tcp, server_hostname="localhost") as tls:
                    if hashlib.sha256(tls.getpeercert(binary_form=True)).hexdigest() == expected:
                        return
        except (OSError, ssl.SSLError):
            pass
        time.sleep(0.5)
    raise RuntimeError("Updated local server did not become ready")


def wait_stopped():
    for _ in range(25):
        try:
            with socket.create_connection(("127.0.0.1", 47800), timeout=1):
                pass
        except ConnectionRefusedError:
            return
        time.sleep(0.2)
    raise RuntimeError("Local server is still running; refusing to copy live databases")


def deploy(config, package, commit, state):
    app_id = config["appId"]
    data = Path(config["homeDirectory"]) / ".var/app" / app_id / "data/jasette"
    current = state / "current"
    old_package = current.resolve() if current.exists() else Path(config["baseline"])
    old_commit = run("flatpak", "info", "--user", "--show-commit", app_id)
    backup = state / "backup"
    if data.is_symlink():
        raise RuntimeError("Jasette data directory must not be a symbolic link")
    subprocess.run(["systemctl", "--user", "stop", "jasette-local-server.service"], check=True)
    backed_up = False
    try:
        wait_stopped()
        if backup.exists():
            shutil.rmtree(backup)
        shutil.copytree(data, backup, symlinks=True)
        backed_up = True
        run("flatpak", "update", "--user", "--noninteractive", f"--commit={commit}", app_id)
        run("nix-env", "--profile", str(current), "--set", str(package))
        run("systemctl", "--user", "start", "jasette-local-server.service")
        healthy(data)
    except Exception:
        run("systemctl", "--user", "stop", "jasette-local-server.service")
        run("flatpak", "update", "--user", "--noninteractive", "--no-pull", f"--commit={old_commit}", app_id)
        run("nix-env", "--profile", str(current), "--set", str(old_package))
        if backed_up:
            shutil.rmtree(data)
            shutil.copytree(backup, data, symlinks=True)
        run("systemctl", "--user", "start", "jasette-local-server.service")
        raise
    subprocess.run(["nix-env", "--profile", str(current), "--delete-generations", "+2"], check=False)
    notify("Updated Jasette. The new version will open next time you launch it.")


def update(config, check_only=False, retry=False):
    state = Path(config["stateDirectory"])
    state.mkdir(parents=True, exist_ok=True, mode=0o700)
    app_id = config["appId"]
    current = state / "current"
    installed = read_release(current if current.exists() else config["baseline"])
    origin = run("flatpak", "info", "--user", "--show-origin", app_id)
    commit = run("flatpak", "remote-info", "--user", "--show-commit", origin, app_id)
    if not re.fullmatch(r"[0-9a-f]{64}", commit):
        raise ValueError("Invalid Flatpak release checksum")
    if commit == installed["flatpakCommit"]:
        print("Jasette is up to date.")
        return
    if check_only:
        print("A new Jasette release is available.")
        return
    failure = state / "failed-release"
    if failure.exists() and failure.read_text() == commit and not retry:
        print("This release previously failed; waiting for a newer release or --retry.")
        return
    try:
        staged = state / "staged"
        if not staged.exists() or read_release(staged)["flatpakCommit"] != commit:
            # Flatpak verifies repository signatures; inspect its downloaded manifest before deployment.
            run("flatpak", "update", "--user", "--noninteractive", "--no-deploy", app_id)
            repo = Path(config["homeDirectory"]) / ".local/share/flatpak/repo"
            manifest = json.loads(run("ostree", f"--repo={repo}", "cat", commit, "/files/manifest.json"))
            package = build_release(config, manifest, commit, state)
        else:
            package = staged.resolve()
        with (state / "deploy.lock").open("w") as lock:
            busy = False
            try:
                fcntl.flock(lock, fcntl.LOCK_EX | fcntl.LOCK_NB)
            except BlockingIOError:
                busy = True
            if busy or client_running(app_id):
                marker = state / "pending-release"
                if not marker.exists() or marker.read_text() != commit:
                    notify("Update ready. Close Jasette to let the next update check install it.")
                    marker.write_text(commit)
                return
            deploy(config, package, commit, state)
        failure.unlink(missing_ok=True)
        (state / "pending-release").unlink(missing_ok=True)
    except Exception:
        failure.write_text(commit)
        notify("Automatic update failed. Check journalctl --user -u jasette-update and jasette-updates/build.log.")
        raise


if __name__ == "__main__":
    os.umask(0o077)
    configuration = json.loads(Path(sys.argv[1]).read_text())
    state = Path(configuration["stateDirectory"])
    state.mkdir(parents=True, exist_ok=True, mode=0o700)
    with (state / "update.lock").open("w") as lock:
        try:
            fcntl.flock(lock, fcntl.LOCK_EX | fcntl.LOCK_NB)
            update(configuration, "--check" in sys.argv[2:], "--retry" in sys.argv[2:])
        except BlockingIOError:
            print("A Jasette update check is already running.")
        except Exception as error:
            print(str(error), file=sys.stderr)
            sys.exit(1)

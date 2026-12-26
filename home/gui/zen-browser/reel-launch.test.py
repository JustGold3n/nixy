"""Check real cold-launch behavior in the active Niri/Wayland session.

Usage: python3 reel-launch.test.py /nix/store/...-zen-twilight
The temporary profile sends web requests to an unavailable local proxy.
"""

import json
import os
from pathlib import Path
import subprocess
import sys
import tempfile
import time

package = Path(sys.argv[1])
root = Path(tempfile.mkdtemp(prefix="zen-reel-launch-test-"))
profile = root / "default"
profile.mkdir()
prefs = {
    "browser.startup.page": 0,
    "browser.startup.homepage_override.mstone": "ignore",
    "browser.shell.checkDefaultBrowser": False,
    "zen.welcome-screen.seen": True,
    "network.proxy.type": 1,
    "network.proxy.http": "127.0.0.1",
    "network.proxy.http_port": 9,
    "network.proxy.ssl": "127.0.0.1",
    "network.proxy.ssl_port": 9,
    "network.dns.disablePrefetch": True,
    "datareporting.policy.dataSubmissionEnabled": False,
}
(profile / "user.js").write_text("".join(
    f"user_pref({json.dumps(key)}, {json.dumps(value)});\n"
    for key, value in prefs.items()
))


def windows():
    result = []
    for window in json.loads(subprocess.check_output(
        ["niri", "msg", "--json", "windows"], text=True
    )):
        if "zen" not in (window.get("app_id") or "").lower():
            continue
        command = Path(f"/proc/{window.get('pid')}/cmdline")
        if command.exists() and os.fsencode(str(profile)) in command.read_bytes():
            result.append(window)
    return result


with (root / "browser.log").open("w") as log:
    child = subprocess.Popen([
        str(package / "bin/zen-twilight"), "--no-remote", "--profile", str(profile),
        "--name", "zen-twilight", "https://www.instagram.com/reel/C1x_23/",
    ], stdout=log, stderr=log, start_new_session=True,
        env=os.environ | {"MOZ_AUTOMATION": "1"})

try:
    for _ in range(150):
        actual = windows()
        little = [window for window in actual
                  if window.get("title", "").startswith("Instagram Reel")
                  and "Little Zen" in window.get("title", "")]
        if little:
            break
        time.sleep(0.1)
    else:
        raise AssertionError(f"No reel popup appeared; isolated log: {root}/browser.log")
    # Let the remaining startup handlers finish before checking for extra windows.
    time.sleep(0.3)
    actual = windows()
    little = [window for window in actual
              if window.get("title", "").startswith("Instagram Reel")
              and "Little Zen" in window.get("title", "")]
    normal = [window for window in actual if window not in little]
    print(f"Cold launch: Little Zen={len(little)}, regular Zen={len(normal)}", flush=True)
    assert len(little) == 1 and not normal, "A reel must open only Little Zen"
    assert little[0]["is_floating"], "The reel must float"
    assert little[0]["layout"]["window_size"] == [500, 1000], "Keep phone dimensions"
finally:
    for window in windows():
        subprocess.run([
            "niri", "msg", "action", "close-window", "--id", str(window["id"]),
        ], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    try:
        child.wait(timeout=3)
    except subprocess.TimeoutExpired:
        child.terminate()

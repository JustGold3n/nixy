"""Exercise real Jasette focus handling with a fake bridge and no network.

Usage: python3 notifications-test.py /nix/store/...-jasette-release
Requires the user's Niri, Flatpak and D-Bus session. Never opens real accounts.
"""
import contextlib
import json
from pathlib import Path
import re
import subprocess
import sys
import tempfile
import time
import uuid

package = Path(sys.argv[1]).resolve()
root = Path(tempfile.mkdtemp(prefix="jasette-notification-test-"))
(root / "data").mkdir()
(root / "data/reglages.json").write_text(json.dumps({
    "theme": "verre", "langue": "en", "notifications": True,
    "apercus_liens": False, "sons_conversation": "aucun",
}))
summary = "Jasette focus test " + uuid.uuid4().hex[:8]
(root / "summary").write_text(summary)
(root / "events").write_text("")
(root / "bridge.py").write_text('''import json,pathlib,sys,threading,time
root=pathlib.Path(__file__).parent
lock=threading.Lock()
def emit(value):
 with lock: print(json.dumps(value),flush=True)
def events():
 with (root/'events').open() as stream:
  while True:
   line=stream.readline()
   if line:emit(json.loads(line))
   else:time.sleep(.02)
threading.Thread(target=events,daemon=True).start()
emit({'ev':'state','state':'ready'})
now=int(time.time()*1000)
for line in sys.stdin:
 try:command=json.loads(line)
 except ValueError:continue
 if command.get('cmd')=='quit':break
 if command.get('cmd')=='conversations':
  emit({'ev':'conversations','items':[{'id':'here','name':'Synthetic inbox','time':now},
   {'id':'other','name':(root/'summary').read_text(),'time':now-1000}]})
  (root/'ready').touch()
 elif command.get('cmd')=='messages':
  emit({'ev':'messages','conv':command.get('conv'),'items':[]})
''')
(root / "bridge").write_text("#!/bin/sh\nunset LD_LIBRARY_PATH\nexec /usr/bin/python3 " + str(root / "bridge.py") + "\n")
(root / "bridge").chmod(0o700)
launcher = (package / "bin/jasette-client").read_text()
closure = Path(re.search(r"done < (/nix/store/[^\s]+/store-paths)", launcher)[1])
executable = re.search(r"--command=(/nix/store/[^\s]+/bin/jasette)", launcher)[1]
library_path = re.search(r"--env='LD_LIBRARY_PATH=([^']+)'", launcher)
if not library_path:
    library_path = re.search(r"--env=LD_LIBRARY_PATH=([^\s]+)", launcher)
assert library_path, "Missing launcher library path"
args = ["flatpak", "run", "--user", "--unshare=network", "--nosocket=x11",
        "--nosocket=fallback-x11", "--no-talk-name=org.mpris.MediaPlayer2.spotify",
        "--filesystem=" + str(root)]
args += ["--filesystem=" + p + ":ro" for p in closure.read_text().splitlines()]
args += ["--env=JASETTE_DATA=" + str(root / "data"), "--env=JASETTE_PONT=" + str(root / "bridge"),
         "--env=LD_LIBRARY_PATH=" + library_path[1], "--env=FONTCONFIG_FILE=/etc/fonts/fonts.conf",
         "--env=PATH=/app/bin:/usr/bin"]
if "--env=NOTIFY_IGNORE_PORTAL=1" in launcher:
    args += ["--env=NOTIFY_IGNORE_PORTAL=1"]
args += ["--command=" + executable, "net.jasette.Jasette"]

def niri(command):
    return json.loads(subprocess.check_output(["niri", "msg", "-j", command]))

def focus(window_id):
    subprocess.run(["niri", "msg", "action", "focus-window", "--id", str(window_id)],
                   check=True, stdout=subprocess.DEVNULL)

def count():
    found = []
    for line in (root / "notifications.jsonl").read_text().splitlines():
        with contextlib.suppress(ValueError):
            value = json.loads(line)
            if value.get("member") == "Notify":
                found.append(value)
    return found

def message(name):
    with (root / "events").open("a") as output:
        output.write(json.dumps({"ev": "message", "item": {
            "id": name, "conv": "other", "text": "Synthetic notification test.",
            "from_me": False, "time": int(time.time() * 1000),
        }}) + "\n")

previous = niri("focused-window")
before = {w["id"] for w in niri("windows")}
window = None
monitor = child = None
match = "type='method_call',interface='org.freedesktop.Notifications',member='Notify',arg3='" + summary + "'"
try:
    with (root / "notifications.jsonl").open("w") as output:
        monitor = subprocess.Popen(["busctl", "--user", "--json=short", "--match=" + match, "monitor"],
                                   stdout=output, stderr=subprocess.DEVNULL)
    with (root / "app.log").open("w") as log:
        child = subprocess.Popen(args, stdout=log, stderr=log, start_new_session=True)
    for _ in range(150):
        windows = [w for w in niri("windows") if w["id"] not in before
                   and w.get("app_id") == "net.jasette.Jasette"]
        if windows and (root / "ready").exists():
            assert len(windows) == 1
            window = windows[0]
            break
        assert child.poll() is None, "Fixture app exited; see " + str(root / "app.log")
        time.sleep(.1)
    assert window, "Fixture window did not appear"
    focus(window["id"])
    time.sleep(.3)
    assert niri("focused-window")["id"] == window["id"]
    message("focused")
    time.sleep(.8)
    assert niri("focused-window")["id"] == window["id"], "Focus changed during the fixture"
    focused = len(count())
    print("Notifications while focused:", focused, flush=True)
    assert previous and previous["id"] != window["id"], "A separate window is needed for background checks"
    focus(previous["id"])
    time.sleep(.3)
    message("background")
    for _ in range(30):
        if len(count()) > focused:
            break
        time.sleep(.1)
    background = len(count()) - focused
    print("Notifications while backgrounded:", background, flush=True)
    assert background == 1, "A background message must notify once"
    assert focused == 0, "Jasette notified while its window was focused"
    assert "--env=NOTIFY_IGNORE_PORTAL=1" in launcher, "Desktop launcher must avoid reused portal IDs"
    server_launcher = (package / "bin/jasette-local-server").read_text()
    assert "--env=NOTIFY_IGNORE_PORTAL=1" in server_launcher, "Background launcher must avoid reused portal IDs"
    assert count()[-1]["payload"]["data"][1] == 0, "New alerts must create new notification IDs"
    print("PASS: focused Jasette stays quiet; background Jasette creates a new notification")
finally:
    if window:
        subprocess.run(["niri", "msg", "action", "close-window", "--id", str(window["id"])],
                       stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    if child:
        with contextlib.suppress(subprocess.TimeoutExpired):
            child.wait(timeout=5)
        if child.poll() is None:
            child.terminate()
    if monitor:
        monitor.terminate()
        monitor.wait(timeout=3)
    print("Isolated fixture:", root)

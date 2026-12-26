"""Exercise the installed Meta login helper without loading sites or user sessions.

Usage: python3 login-test.py NATIVE_EXECUTABLE CLOSURE_PATHS [LIBRARY_PATH]
Requires the user's running Wayland session and installed Jasette Flatpak.
"""

from pathlib import Path
import subprocess
import sys

probe = r'''
from pathlib import Path
import runpy, sys, tempfile
import os
assert "LD_LIBRARY_PATH" not in os.environ, "GTK login helpers inherited the native client's library overrides"
native = Path(sys.argv[1]).resolve()
helper = native.parent / "jasette-connexion-meta.py"
assert helper.is_file(), f"Messenger/Instagram login helper missing next to {native}"
for path in native.parent.glob("jasette-connexion*.py"):
    assert path.is_file(), f"Broken login helper: {path.name}"
print("META_LOGIN_HELPER_FOUND", flush=True)
namespace = runpy.run_path(str(helper), run_name="jasette_login_probe")
Gtk, GLib, WebKit = (namespace[name] for name in ("Gtk", "GLib", "WebKit"))
# Render the real helper windows with temporary browser storage and no network loads.
WebKit.WebView.load_uri = lambda self, uri: self.load_html("<html><body>Jasette login renderer test</body></html>", "about:blank")
application_id = next(value for value in namespace["main"].__code__.co_consts
                      if isinstance(value, str) and value.endswith(".ConnexionMeta"))
application = Gtk.Application(application_id=application_id)
assert application.register(None)
for platform in ("messenger", "instagram"):
    with tempfile.TemporaryDirectory(prefix="jasette-login-test-") as temporary:
        namespace["Connexion"].__init__.__globals__["DONNEES"] = Path(temporary)
        window = namespace["Connexion"](application, platform)
        loop = GLib.MainLoop()
        state = {"text": None, "error": None, "requested": False}
        def evaluated(view, result, _data):
            try:
                state["text"] = view.evaluate_javascript_finish(result).to_string()
            except Exception as error:
                state["error"] = str(error)
            loop.quit()
        def loaded(view, event):
            if event == WebKit.LoadEvent.FINISHED and not state["requested"]:
                state["requested"] = True
                view.evaluate_javascript("document.body.innerText", -1, None, None, None, evaluated, None)
        def terminated(view, reason):
            state["error"] = f"WebKit renderer terminated: {reason}"
            loop.quit()
        load_handler = window.vue.connect("load-changed", loaded)
        crash_handler = window.vue.connect("web-process-terminated", terminated)
        window.present()
        timeout = GLib.timeout_add(10000, lambda: (loop.quit(), False)[1])
        loop.run()
        GLib.source_remove(timeout)
        assert window.get_mapped(), f"{platform} login window did not appear"
        assert state["text"] == "Jasette login renderer test", f"{platform} browser failed: {state}"
        window.vue.disconnect(load_handler)
        window.vue.disconnect(crash_handler)
        window.fini = True
        window.destroy()
        print(platform.upper() + "_LOGIN_WINDOW_READY", flush=True)
'''

if __name__ == "__main__":
    native, closure, *libraries = sys.argv[1:]
    paths = Path(closure).read_text().splitlines()
    result = subprocess.run([
        "flatpak", "run", "--user", *[f"--filesystem={path}:ro" for path in paths],
        *([f"--env=LD_LIBRARY_PATH={libraries[0]}"] if libraries else ["--unset-env=LD_LIBRARY_PATH"]),
        f"--env=PATH={Path(native).parent}:/app/bin:/usr/bin",
        "--nosocket=x11", "--nosocket=fallback-x11", "--unshare=ipc",
        "--command=sh", "net.jasette.Jasette", "-c", 'exec python3 "$@"',
        "jasette-login-test", "-c", probe, native,
    ])
    sys.exit(result.returncode)

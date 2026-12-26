import os
from pathlib import Path
import re
import sys
import tempfile
import tomllib


def enable(folder, fallback):
    marker = folder / "wallpaper-enabled"
    if marker.exists():
        return

    settings = folder / "settings.toml"
    old = settings.read_text() if settings.exists() else ""
    expected = tomllib.loads(old) | {"mode": "theme", "theme": "amane"}
    # shortcut: Strata saves these root keys as single-line strings; use a TOML editor if that format changes.
    updated = re.sub(r'(?m)^(mode|theme)\s*=\s*["\'][^"\'\n]*["\'][ \t]*(?:#.*)?$', "", old)
    updated = 'mode = "theme"\ntheme = "amane"\n' + updated
    assert tomllib.loads(updated) == expected, "Strata preferences must be preserved"

    themes = folder / "themes"
    themes.mkdir(parents=True, exist_ok=True)
    palette = themes / "amane.toml"
    if not palette.exists():
        palette.write_text(fallback.read_text())
    with tempfile.NamedTemporaryFile(mode="w", dir=folder, delete=False) as output:
        output.write(updated)
    os.replace(output.name, settings)
    marker.touch()


if __name__ == "__main__":
    enable(Path(sys.argv[1]), Path(sys.argv[2]))

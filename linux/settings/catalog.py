"""Read installed options; never install packages or modify sources."""
import os
from pathlib import Path
import re
import subprocess
import shutil

NAME = re.compile(r"[a-zA-Z0-9][a-zA-Z0-9 ._-]{0,127}")

def ordered(names):
    return sorted({n for n in names if NAME.fullmatch(n)}, key=str.casefold)

def font_list(pattern=""):
    if not shutil.which("fc-list"):
        return []
    try:
        result = subprocess.run(["fc-list", pattern, "-f", "%{family}\n"], capture_output=True,
                                text=True, check=True, timeout=5)
        return ordered(n.strip() for line in result.stdout.splitlines() for n in line.split(","))
    except (OSError, subprocess.SubprocessError):
        return []

def icon_roots(home, env=os.environ):
    data = Path(env.get("XDG_DATA_HOME") or home / ".local/share")
    return [home / ".icons", data / "icons", *(Path(p) / "icons" for p in
             (env.get("XDG_DATA_DIRS") or "/usr/local/share:/usr/share").split(":") if p)]

def is_hyprcursor(home, name, env=os.environ):
    return bool(NAME.fullmatch(name)) and any((root/name/manifest).is_file()
        for root in icon_roots(home,env) for manifest in ("manifest.hl","manifest.toml"))

def is_xcursor(home, name, env=os.environ):
    return bool(NAME.fullmatch(name)) and any((root/name/"cursors").is_dir()
        for root in icon_roots(home,env))


def theme_options(home, env=os.environ):
    cursors, icons = [], []
    for root in icon_roots(home,env):
        try:
            for path in root.iterdir():
                if (path / "cursors").is_dir() or any((path/m).is_file() for m in ("manifest.hl","manifest.toml")):
                    cursors.append(path.name)
                if (path / "index.theme").is_file():
                    # Cursor-only themes also carry index.theme, but lack icon directories.
                    if any(p.is_dir() and p.name != "cursors" for p in path.iterdir()):
                        icons.append(path.name)
        except OSError:
            continue
    return {"cursorTheme": ordered(cursors), "iconTheme": ordered(icons)}

def installed_options(home):
    return {"fontFamily": font_list(), "fontMono": ordered(font_list(":spacing=100") + font_list(":spacing=110")),
            **theme_options(home)}

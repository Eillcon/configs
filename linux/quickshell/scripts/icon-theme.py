#!/usr/bin/env python3
"""Resolve installed freedesktop icons for hot shell theme changes."""
import configparser
import json
import os
from pathlib import Path
import re
import sys

NAME = re.compile(r"[a-zA-Z0-9][a-zA-Z0-9 ._-]{0,127}")


def roots(home, env=os.environ):
    return [home / ".icons", Path(env.get("XDG_DATA_HOME") or home / ".local/share") / "icons",
            *(Path(p) / "icons" for p in (env.get("XDG_DATA_DIRS") or "/usr/local/share:/usr/share").split(":") if p)]


def resolve_theme(theme, locations, size=32):
    seen = set()
    result = {}

    def visit(name):
        if not NAME.fullmatch(name) or name in seen:
            return
        seen.add(name)
        choices = {}
        parents = []
        for order, root in enumerate(locations):
            folder = root / name
            index = configparser.ConfigParser(interpolation=None, strict=False)
            try:
                if not index.read(folder / "index.theme", encoding="utf-8"):
                    continue
                section = index["Icon Theme"]
                parents.extend(section.get("Inherits", "").split(","))
                dirs = dict.fromkeys((section.get("Directories", "") + "," + section.get("ScaledDirectories", "")).split(","))
                for directory in dirs:
                    path = Path(directory.strip())
                    if not directory or path.is_absolute() or ".." in path.parts or str(path) not in index:
                        continue
                    meta = index[str(path)]
                    scale = meta.getint("Scale", 1)
                    nominal = meta.getint("Size", size) * scale
                    kind = meta.get("Type", "Threshold")
                    low = meta.getint("MinSize", nominal//scale) * scale if kind == "Scalable" else nominal
                    high = meta.getint("MaxSize", nominal//scale) * scale if kind == "Scalable" else nominal
                    if kind == "Threshold":
                        threshold = meta.getint("Threshold", 2) * scale
                        low, high = nominal-threshold, nominal+threshold
                    distance = max(low-size, size-high, 0)
                    try:
                        for icon in (folder / path).iterdir():
                            if icon.suffix.lower() not in (".svg", ".png", ".xpm") or not icon.is_file():
                                continue
                            rank = (distance, order, icon.suffix.lower() != ".svg", str(icon))
                            if icon.stem not in choices or rank < choices[icon.stem][0]:
                                choices[icon.stem] = (rank, icon.absolute().as_uri())
                    except OSError:
                        continue
            except (OSError, ValueError, KeyError, configparser.Error):
                continue
        for icon, (_, url) in choices.items():
            result.setdefault(icon, url)
        for parent in parents:
            visit(parent.strip())

    visit(theme)
    visit("hicolor")
    return result


if __name__ == "__main__":
    print(json.dumps({name: resolve_theme(name, roots(Path.home())) for name in dict.fromkeys(sys.argv[1:]) if NAME.fullmatch(name)}, separators=(",", ":")))

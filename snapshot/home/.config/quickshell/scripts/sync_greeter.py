#!/usr/bin/env python3

import json
import os
import shutil
import sys
import re
import tempfile
from pathlib import Path

target = Path("/var/lib/impasto/appearance")
colors = json.loads(sys.argv[1])
wallpaper = Path(sys.argv[2])

palette = {
    "background": colors["background"],
    "foreground": colors["text"]
}

for value in palette.values():
    if not re.fullmatch(r"#[0-9a-fA-F]{6}", value):
        raise ValueError("Invalid palette colour")

if not wallpaper.is_file():
    raise FileNotFoundError(wallpaper)

def atomic_write(name, writer):
    fd, temp = tempfile.mkstemp(dir=target)
    os.close(fd)
    try:
        writer(temp)
        os.chmod(temp, 0o644)
        os.replace(temp, target / name)
    finally:
        if os.path.exists(temp):
            os.unlink(temp)

atomic_write("wallpaper", lambda p: shutil.copyfile(wallpaper, p))
atomic_write("palette.json", lambda p: Path(p).write_text(json.dumps(palette)))

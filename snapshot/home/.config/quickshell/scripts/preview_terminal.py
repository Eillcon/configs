#!/usr/bin/env python3
import sys
import json
import glob
import shutil
import subprocess

from theme_manager import (
    build_terminal_palette,
    ground_background,
    KITTY_SOCKETS,
)

colors = json.loads(sys.argv[1])
kitten = shutil.which("kitten")

if not kitten or not colors:
    sys.exit(0)

palette = {}

for line in build_terminal_palette(colors).splitlines():
    if line.strip() and not line.startswith("#"):
        key, value = line.split(None, 1)
        palette[key] = value

background = ground_background()
if background:
    palette["background"] = background

arguments = [f"{key}={value}" for key, value in palette.items()]

for socket in sorted(glob.glob(KITTY_SOCKETS)):
    subprocess.run(
        [kitten, "@", "--to", f"unix:{socket}",
         "set-colors", "--all", *arguments],
        capture_output=True,
        timeout=5,
    )

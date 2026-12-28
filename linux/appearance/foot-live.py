#!/usr/bin/env python3
"""Update Foot terminal colours without restarting terminal sessions."""
import json
import os
import re
import stat
import subprocess
import sys
from generate import values

colors = json.loads(sys.argv[1])
if not all(re.fullmatch(r"#[0-9a-fA-F]{6}", c) for c in colors.values()):
    raise SystemExit("Invalid palette")
palette = values({"colors": colors, "style": {}, "components": {}}, "foot")
commands = [(10, colors["text"]), (11, colors["background"]),
            (12, colors["accent"]), (17, colors["accent"]), (19, colors["accentText"])]
payload = "".join(f"\x1b]{n};{c}\x1b\\" for n, c in commands)
for i in range(16):
    key = f"regular{i}" if i < 8 else f"bright{i-8}"
    payload += f"\x1b]4;{i};#{palette[key]}\x1b\\"
rows = subprocess.check_output(["ps", "-u", str(os.getuid()), "-o", "pid=,ppid=,tty=,comm="], text=True)
processes = {}
for row in rows.splitlines():
    pid, parent, tty, name = row.split(None, 3)
    processes[int(pid)] = (int(parent), tty, name)
terminals = set()
for pid, (parent, tty, name) in processes.items():
    if not re.fullmatch(r"pts/\d+", tty):
        continue
    # Only direct Foot children: avoid unrelated or nested terminal sessions.
    if processes.get(parent, (0, "", ""))[2] == "foot":
        terminals.add(tty)
for tty in terminals:
    try:
        fd = os.open("/dev/" + tty, os.O_WRONLY | os.O_NOCTTY | os.O_NONBLOCK | os.O_NOFOLLOW)
        try:
            info = os.fstat(fd)
            if stat.S_ISCHR(info.st_mode) and info.st_uid == os.getuid():
                os.write(fd, payload.encode())
        finally:
            os.close(fd)
    except OSError as exc:
        print(f"{tty}: {exc}", file=sys.stderr)

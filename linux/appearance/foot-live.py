#!/usr/bin/env python3
"""Update Foot terminal colours without restarting terminal sessions."""
import json
import os
import re
import stat
import subprocess
import sys
from generate import foot_palette_payload


def main():
    payload = foot_palette_payload(json.loads(sys.argv[1]))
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


if __name__ == "__main__":
    main()

"""Refresh only Foot instances launched with this persistent profile's config.

Linux PTY master fdinfo exposes tty-index. Write OSC output to the matching
owner's slave, not input to the application; no signals, daemon or sudo.
"""
import configparser
import os
from pathlib import Path
import re
import select
import stat
import time


def color(value):
    if not re.fullmatch(r"[0-9a-fA-F]{6}", value):
        raise ValueError("Invalid Foot RGB color")
    return "#" + value


def payload(config):
    ini = configparser.ConfigParser(interpolation=None)
    ini.read_string(config)
    c = ini["colors-dark"]
    alpha = float(c["alpha"])
    if not 0 <= alpha <= 1:
        raise ValueError("Invalid Foot alpha")
    bg = color(c["background"])[1:]
    rgba = "rgba:" + "/".join([bg[i:i+2] for i in (0, 2, 4)] + [f"{round(alpha * 255):02x}"])
    pairs = [
        (10, color(c["foreground"])), (11, rgba),
        (12, color(c["cursor"].split()[1])),
        (17, color(c["selection-background"])), (19, color(c["selection-foreground"])),
    ]
    for i in range(16):
        pairs.append((4, f"{i};{color(c[('regular' if i < 8 else 'bright') + str(i % 8)])}"))
    # ST terminator is supported by Foot and does not ring the bell.
    return "".join(f"\x1b]{code};{value}\x1b\\" for code, value in pairs).encode("ascii")


def owns_profile(pid_dir, config, uid):
    try:
        if pid_dir.stat().st_uid != uid or (pid_dir / "comm").read_text().strip() != "foot":
            return False
        args = (pid_dir / "cmdline").read_bytes().split(b"\0")
        config = os.fsencode(config)
        return any((arg in (b"-c", b"--config") and i + 1 < len(args) and args[i + 1] == config)
                   or arg in (b"-c=" + config, b"--config=" + config)
                   for i, arg in enumerate(args))
    except (OSError, ValueError):
        return False


def tty_index(info):
    match = re.search(r"(?m)^tty-index:\s*([0-9]+)\s*$", info)
    return int(match[1]) if match else None


def pty_masters(pid_dir):
    try:
        entries = list((pid_dir / "fdinfo").iterdir())
    except OSError:
        return
    for info in entries:
        try:
            index = tty_index(info.read_text())
        except (OSError, ValueError):
            continue
        if index is not None:
            yield info, index


def write_output(fd, data):
    deadline = time.monotonic() + 0.25
    while data:
        try:
            sent = os.write(fd, data)
            if sent <= 0:
                raise OSError("PTY write made no progress")
            data = data[sent:]
        except BlockingIOError:
            remaining = deadline - time.monotonic()
            if remaining <= 0 or not select.select([], [fd], [], remaining)[1]:
                raise TimeoutError("PTY output stalled")


def refresh(config, proc=Path("/proc"), pts=Path("/dev/pts"), uid=None, appearance=None):
    uid = os.getuid() if uid is None else uid
    config = config.resolve()
    data = payload(config.read_text() if appearance is None else appearance)
    updated = set()
    failures = 0
    for pid in proc.iterdir():
        if not pid.name.isdecimal() or not owns_profile(pid, config, uid):
            continue
        found = False
        for info, index in pty_masters(pid):
            found = True
            if index in updated:
                continue
            fd = None
            try:
                fd = os.open(pts / str(index), os.O_WRONLY | os.O_NONBLOCK | os.O_NOCTTY | os.O_NOFOLLOW)
                st = os.fstat(fd)
                # Recheck the master and process after opening: tolerate terminal
                # exit/race without targeting a reused PTY of another program.
                if (not stat.S_ISCHR(st.st_mode) or st.st_uid != uid or
                    not owns_profile(pid, config, uid) or tty_index(info.read_text()) != index):
                    raise OSError("PTY no longer belongs to managed Foot")
                write_output(fd, data)
                updated.add(index)
            except OSError:
                failures += 1
            finally:
                if fd is not None:
                    os.close(fd)
        if not found:
            failures += 1
    return len(updated), failures

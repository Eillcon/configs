"""Compose Starship's native module data into context-aware Powerline segments.

The parent Starship custom module safely escapes shell-sensitive output. Only
SGR colour sequences generated here are passed through to the terminal.
"""
import argparse
import ctypes
import os
from pathlib import Path
import re
import subprocess
import unicodedata

RESET = "\x1b[0m"
HEX = re.compile(r"#[0-9a-fA-F]{6}")
LEFT, RIGHT = "", ""
CAP_LEFT, CAP_RIGHT = "", ""


def clean(text):
    # Repository, branch and directory names may contain control characters.
    return "".join(c for c in text if unicodedata.category(c) not in {"Cc", "Cf", "Cs"} or c == "\u200d").strip()


def parse(output):
    data = {}
    languages = []
    for line in output.split("\n"):
        key, sep, value = line.partition("=")
        value = clean(value)
        if not sep or not value:
            continue
        if key == "language":
            languages.append(value)
        elif key in {"time", "identity", "directory", "repository", "branch", "status", "operation"}:
            data.setdefault(key, value)
    # Right is built from the OUTER edge inward, like the left.
    left = [data.get(k) for k in ("time", "identity", "directory")] + [" · ".join(languages)]
    right = [data.get(k) for k in ("repository", "branch", "status", "operation")] if data.get("repository") else []
    return [s for s in left if s], [s for s in right if s]


def sgr(fg, bg=None):
    def color(value, prefix):
        if isinstance(value, int):
            return f"{prefix};5;{value}"
        rgb = ";".join(str(int(value[i:i+2], 16)) for i in (1, 3, 5))
        return f"{prefix};2;{rgb}"
    return "\x1b[" + color(fg, 38) + (";" + color(bg, 48) if bg is not None else ";49") + "m"


def chain(labels, palette, reverse=False):
    """Each transition belongs to adjacent visible segments, not module IDs."""
    out = []
    entries = list(zip(labels, palette))
    if reverse:
        entries.reverse()
    if entries and not reverse:
        out.append(sgr(entries[0][1][0]) + CAP_LEFT)
    for i, (label, (bg, fg)) in enumerate(entries):
        if reverse:
            previous = entries[i-1][1][0] if i else None
            out.append(sgr(bg, previous) + RIGHT)
        out.append(sgr(fg, bg) + " " + label + " ")
        if not reverse:
            following = entries[i+1][1][0] if i+1 < len(entries) else None
            out.append(sgr(bg, following) + LEFT)
    if entries and reverse:
        out.append(sgr(entries[-1][1][0]) + CAP_RIGHT)
    return "".join(out) + RESET if out else ""


def width(text):
    # Linux's locale-aware libc wcwidth handles CJK and combining characters;
    # Nerd Font Powerline separators are explicitly one cell.
    wcwidth = ctypes.CDLL(None).wcwidth
    wcwidth.argtypes = [ctypes.c_wchar]
    wcwidth.restype = ctypes.c_int
    return sum(1 if c in (LEFT, RIGHT, CAP_LEFT, CAP_RIGHT) else max(0, wcwidth(c)) for c in text)


def chain_width(labels):
    return sum(width(label) + 3 for label in labels) + bool(labels)


def compose(left, right, palette, columns):
    l, r = chain(left, palette), chain(right, palette, reverse=True)
    lw, rw = chain_width(left), chain_width(right)
    # Leave the last terminal cell free to avoid triggering automatic wrap.
    if not right:
        return l
    if lw + rw + 1 < columns:
        return l + " " * (columns - 1 - lw - rw) + r
    # A narrow terminal cannot hold both sides on one row without hiding Git
    # information. Preserve every indicator, moving Git to its own row.
    return l + "\n" + " " * max(0, columns - 1 - rw) + r


def terminal_columns():
    # The custom command's stdout is piped; the controlling TTY is authoritative.
    try:
        fd = os.open("/dev/tty", os.O_RDONLY | os.O_NOCTTY)
        try:
            columns = os.get_terminal_size(fd).columns
            if columns > 0:
                return columns
        finally:
            os.close(fd)
    except OSError:
        pass
    try:
        return max(1, int(os.environ.get("COLUMNS", "80")) or 80)
    except ValueError:
        return 80


def native_data():
    env = {**os.environ, "STARSHIP_CONFIG": str(Path(__file__).with_name("modules.toml")),
           "STARSHIP_SHELL": "unknown"}
    try:
        result = subprocess.run(["starship", "prompt"], env=env, capture_output=True,
                                text=True, errors="replace", timeout=1.5, check=True)
        return parse(result.stdout)
    except (OSError, subprocess.SubprocessError):
        # The outer native Starship character still renders on failure.
        return [], []


def active_palette(fallback):
    state = Path(os.environ.get("XDG_STATE_HOME", str(Path.home() / ".local/state")))
    try:
        slots = dict(line.split() for line in (state / "quickshell/kitty-palette.conf").read_text().splitlines()
                     if len(line.split()) == 2 and not line.startswith("#"))
        accent, foreground = slots["color6"], slots["color7"]
        if not all(HEX.fullmatch(c) for c in (accent, foreground)):
            return fallback
        def rgb(c):
            return [int(c[i:i+2], 16) for i in (1, 3, 5)]
        def lum(c):
            channels = [v / 255 for v in rgb(c)]
            return sum(w * (v / 12.92 if v <= .04045 else ((v + .055) / 1.055) ** 2.4)
                       for w, v in zip((.2126, .7152, .0722), channels))
        result = []
        for i in range(4):
            bg = "#" + "".join(f"{round(a + (b-a)*i*.25):02x}" for a,b in zip(rgb(accent),rgb(foreground)))
            result.append((bg, "#000000" if lum(bg) > .179 else "#ffffff"))
        return result
    except (OSError, KeyError, ValueError):
        return fallback


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("colors", nargs=8, type=str, help="Four background/foreground RGB or ANSI index pairs")
    args = parser.parse_args()
    if all(HEX.fullmatch(color) for color in args.colors):
        colors = args.colors
    elif all(color.isascii() and color.isdecimal() and 0 <= int(color) <= 255 for color in args.colors):
        colors = list(map(int, args.colors))
    else:
        parser.error("Expected validated RGB hex colors or ANSI indices")
    palette = active_palette(list(zip(colors[::2], colors[1::2])))
    left, right = native_data()
    print(compose(left, right, palette, terminal_columns()), end="")


if __name__ == "__main__":
    main()

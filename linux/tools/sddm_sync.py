#!/usr/bin/python3 -I
"""Root-owned SDDM publisher. No arguments, repository imports or user paths."""
import configparser
import fcntl
import hashlib
import json
import math
import os
from pathlib import Path
import re
import shutil
import signal
import stat
import sys
import tempfile

INSTALL_DIR = Path("/usr/local/lib/configs-sddm")
HELPER = INSTALL_DIR / "publish"
THEMES = Path("/usr/share/sddm/themes")
CONFIG_DIR = Path("/etc/sddm.conf.d")
CONFIG = CONFIG_DIR / "90-configs-lock.conf"
MARKER = "# configs: managed lock-style SDDM theme\n"
STATIC = ("Main.qml", "Choice.qml", "Action.qml", "metadata.desktop", "theme.conf",
          "IslandBackground.qml", "PasswordBackdrop.qml")
MAX_WALLPAPER = 20 * 1024 * 1024
MAX_REQUEST = 64 * 1024
MAX_CACHE = 256 * 1024 * 1024
MAX_THEMES = 512
NAME = re.compile(r"configs-lock-[0-9a-f]{20}")


def require(ok, message):
    if not ok:
        raise ValueError(message)


def root_owned(path, directory=False):
    entry = path.lstat()
    require(entry.st_uid == 0 and not entry.st_mode & 0o022 and
            (stat.S_ISDIR(entry.st_mode) if directory else
             stat.S_ISREG(entry.st_mode) and entry.st_nlink == 1),
            f"Unsafe system path: {path}")


def root_chain(path):
    for parent in reversed((path, *path.parents)):
        root_owned(parent, directory=True)


def theme_name(files):
    digest = hashlib.sha256()
    for name, content in sorted(files.items()):
        digest.update(name.encode() + b"\0" + hashlib.sha256(content).digest())
    return "configs-lock-" + digest.hexdigest()[:20]


def current_config():
    if not CONFIG.exists() and not CONFIG.is_symlink():
        return None
    root_owned(CONFIG)
    value = CONFIG.read_text()
    require(value.startswith(MARKER) and re.fullmatch(r"\[Theme\]\nCurrent=(configs-lock-[0-9a-f]{20})\n(?:CursorTheme=[a-zA-Z0-9][a-zA-Z0-9 ._-]{0,127}\nCursorSize=[0-9]{1,3}\n)?",
                                                      value[len(MARKER):]), "Refusing to replace unowned SDDM configuration")
    return value


def check_config_conflicts(legacy=Path("/etc/sddm.conf")):
    for path in sorted(CONFIG_DIR.glob("*.conf")) + [legacy]:
        if path == CONFIG or not path.exists():
            continue
        root_owned(path)
        parser = configparser.ConfigParser(interpolation=None, strict=False)
        parser.optionxform = str
        parser.read_string(path.read_text())
        require(not parser.get("Theme", "ThemeDir", fallback="").strip() or
                parser.get("Theme", "ThemeDir").strip().rstrip("/") == str(THEMES),
                f"Custom ThemeDir in {path}; review manually")
        if path.name > CONFIG.name or path == legacy:
            require(not any(parser.has_option("Theme", key) for key in ("Current", "CursorTheme", "CursorSize")),
                    f"Theme selection in {path} overrides {CONFIG}; review manually")


def verify_directory(destination, files):
    root_owned(destination, directory=True)
    require(set(p.name for p in destination.iterdir()) == set(files), "Unexpected managed theme contents")
    for filename, content in files.items():
        path = destination / filename
        root_owned(path)
        require(path.read_bytes() == content, f"Existing theme differs: {path}")


def config_content(files):
    content = MARKER + f"[Theme]\nCurrent={theme_name(files)}\n"
    if "Appearance.qml" in files:
        line = files["Appearance.qml"].decode().splitlines()[2]
        style = json.loads(json.loads(line.split("JSON.parse(", 1)[1].rsplit(")", 1)[0]))["style"]
        require(font(style["cursorTheme"]) and type(style["cursorSize"]) is int and 1 <= style["cursorSize"] <= 128, "Invalid cursor settings")
        content += f"CursorTheme={style['cursorTheme']}\nCursorSize={style['cursorSize']}\n"
    return content


def verify(files):
    root_chain(THEMES)
    root_chain(CONFIG_DIR)
    check_config_conflicts()
    name = theme_name(files)
    require(current_config() == config_content(files),
            "Selected SDDM theme differs from committed appearance; run --apply")
    verify_directory(THEMES / name, files)


def appearance_qml(appearance, island):
    # Never interpolate raw user strings as QML expressions. All data is parsed
    # from a JSON string literal by the fixed greeter, not evaluated as code.
    def literal(value):
        return json.dumps(json.dumps(value, ensure_ascii=True, sort_keys=True, allow_nan=False))
    return ("import QtQuick\nQtObject {\n"
            f"    readonly property var data: JSON.parse({literal(appearance)})\n"
            f"    readonly property var island: JSON.parse({literal(island)})\n"
            "}\n").encode()


def fields(obj, validators):
    require(type(obj) is dict and set(obj) == set(validators), "Unexpected appearance fields")
    for key, validate in validators.items():
        require(validate(obj[key]), f"Invalid greeter appearance field: {key}")


def number(low, high):
    return lambda v: type(v) in (int, float) and math.isfinite(v) and low <= v <= high


def colour(v):
    return type(v) is str and re.fullmatch(r"#[0-9a-fA-F]{6}", v) is not None


def font(v):
    return type(v) is str and re.fullmatch(r"[a-zA-Z0-9][a-zA-Z0-9 ._-]{0,127}", v) is not None


COLORS = ("background", "surface", "surfaceHover", "border", "text", "textMuted", "accent", "accentText", "red")
STYLE = {"cursorTheme": font, "cursorSize": lambda v: type(v) is int and 1 <= v <= 128, "fontFamily": font, "fontMono": font, "borderWidth": number(0, 20),
         "padding": number(0, 100), "radius": number(0, 100), "terminalFontSize": number(1, 100)}
PANEL = {"height": number(1, 200), "islandWidth": number(1, 10000),
         "notchRadius": number(0, 200), "spacing": number(0, 100)}
ISLAND = {"blurEnabled": lambda v: type(v) is bool, "blurSize": number(0, 100),
          "blurPasses": number(0, 20), "corner": number(0, 100), "opacity": number(0, 1),
          "clockPixels": number(1, 200), "outline": number(0, 20)}


def validate_data(appearance, island):
    fields(appearance, {"colors": lambda v: type(v) is dict, "style": lambda v: type(v) is dict,
                        "panel": lambda v: type(v) is dict})
    fields(appearance["colors"], dict.fromkeys(COLORS, colour))
    fields(appearance["style"], STYLE)
    fields(appearance["panel"], PANEL)
    fields(island, {**ISLAND, "colors": lambda v: type(v) is dict, "style": lambda v: type(v) is dict})
    fields(island["colors"], dict.fromkeys(("background", "border", "text"), colour))
    fields(island["style"], {"fontMono": font})


def files_from_request(request, static, wallpaper):
    fields(request, {"appearance": lambda v: type(v) is dict, "island": lambda v: type(v) is dict,
                     "wallpaper": lambda v: type(v) is str and re.fullmatch(r"[0-9a-f]{64}", v), "expected": lambda v: type(v) is str and NAME.fullmatch(v)})
    appearance, island = request["appearance"], request["island"]
    validate_data(appearance, island)
    # The selected image is installed with normal admin authority, never
    # supplied by the passwordless caller. Root does not decode images.
    require(hashlib.sha256(wallpaper).hexdigest() == request["wallpaper"] and
            12 <= len(wallpaper) <= MAX_WALLPAPER and wallpaper[:4] == b"RIFF" and
            wallpaper[8:12] == b"WEBP" and int.from_bytes(wallpaper[4:8], "little") == len(wallpaper)-8,
            "Invalid or unapproved WebP wallpaper")
    require(set(static) == set(STATIC), "Incomplete trusted greeter templates")
    files = {**static, "Appearance.qml": appearance_qml(appearance, island), "wallpaper.webp": wallpaper}
    require(theme_name(files) == request["expected"], "Trusted SDDM template version differs; run --install-sync")
    return files


def cache_room(files):
    # Never remove an old greeter that may still be running. Bound the total
    # cache a non-interactive caller can create; administrator can clean it.
    total = sum(map(len, files.values()))
    count = 1
    for directory in THEMES.iterdir():
        if not NAME.fullmatch(directory.name):
            continue
        root_owned(directory, directory=True)
        count += 1
        for entry in directory.iterdir():
            root_owned(entry)
            total += entry.stat().st_size
    require(total <= MAX_CACHE and count <= MAX_THEMES, "SDDM theme cache full; administrator must prune unused configs-lock themes")


def publish(files):
    root_chain(THEMES)
    root_chain(CONFIG_DIR)
    previous = current_config()
    check_config_conflicts()
    name = theme_name(files)
    destination = THEMES / name
    if destination.exists() or destination.is_symlink():
        verify_directory(destination, files)
    else:
        cache_room(files)
        stage = Path(tempfile.mkdtemp(prefix=".configs-lock-", dir=THEMES))
        try:
            for filename, content in files.items():
                require(filename in (*STATIC, "Appearance.qml", "wallpaper.webp"), "Unexpected theme file")
                path = stage / filename
                path.write_bytes(content)
                path.chmod(0o644)
            stage.chmod(0o755)
            stage.rename(destination)
        finally:
            if stage.exists():
                shutil.rmtree(stage)
    verify_directory(destination, files)
    content = config_content(files)
    if previous != content:
        fd, temp = tempfile.mkstemp(prefix=".configs-lock-", dir=CONFIG_DIR)
        try:
            with os.fdopen(fd, "w") as stream:
                stream.write(content)
                stream.flush()
                os.fchmod(stream.fileno(), 0o644)
                os.fsync(stream.fileno())
            require(current_config() == previous, "SDDM selection changed during publication")
            os.replace(temp, CONFIG)
        finally:
            Path(temp).unlink(missing_ok=True)
    verify(files)
    return destination


def main():
    try:
        require(os.geteuid() == 0 and len(sys.argv) == 1, "Root publisher accepts no arguments")
        os.umask(0o077)
        root_chain(INSTALL_DIR)
        signal.alarm(10)
        data = sys.stdin.buffer.read(MAX_REQUEST + 1)
        signal.alarm(0)
        require(len(data) <= MAX_REQUEST, "Oversized SDDM request")
        request = json.loads(data)
        static = {}
        for filename in STATIC:
            path = INSTALL_DIR / filename
            root_owned(path)
            static[filename] = path.read_bytes()
        # A fixed digest filename is the only image lookup; no user paths.
        require(type(request) is dict and type(request.get("wallpaper")) is str and
                re.fullmatch(r"[0-9a-f]{64}", request["wallpaper"]), "Invalid wallpaper digest")
        image = INSTALL_DIR / ("wallpaper-" + request["wallpaper"] + ".webp")
        root_owned(image)
        require(image.stat().st_size <= MAX_WALLPAPER, "Oversized approved wallpaper")
        files = files_from_request(request, static, image.read_bytes())
        lock = INSTALL_DIR / "publish.lock"
        fd = os.open(lock, os.O_CREAT | os.O_NOFOLLOW | os.O_RDWR, 0o600)
        try:
            root_owned(lock)
            fcntl.flock(fd, fcntl.LOCK_EX)
            print(publish(files))
        finally:
            os.close(fd)
        return 0
    except (OSError, ValueError, TypeError, KeyError, OverflowError, RecursionError, configparser.Error) as exc:
        print(f"SDDM publisher: {exc}", file=sys.stderr)
        return 1


if __name__ == "__main__":
    sys.exit(main())

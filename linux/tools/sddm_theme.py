"""Build the lock-style SDDM theme as the user; publish immutable root-owned assets on explicit apply."""
import argparse
import configparser
import hashlib
import json
import os
from pathlib import Path
import re
import shutil
import stat
import subprocess
import sys
import tempfile

from resolve import ROOT, require
sys.path.insert(0, str(ROOT / "linux"))
from appearance.generate import component, resolve_appearance, wallpapers

THEMES = Path("/usr/share/sddm/themes")
CONFIG_DIR = Path("/etc/sddm.conf.d")
CONFIG = CONFIG_DIR / "90-configs-lock.conf"
MARKER = "# configs: managed lock-style SDDM theme\n"
FILES = ("Main.qml", "Choice.qml", "Action.qml", "metadata.desktop", "theme.conf")


def selection(home):
    directory = home / ".configs-rework-state"
    path = directory / "state.json"
    if not directory.exists() and not directory.is_symlink():
        return "f40", "fixed", None
    require(not directory.is_symlink() and directory.is_dir() and
            directory.stat().st_uid == os.getuid() and
            stat.S_IMODE(directory.stat().st_mode) == 0o700, "Unsafe deployment state directory")
    if not path.exists() and not path.is_symlink():
        return "f40", "fixed", None
    require(not path.is_symlink() and path.is_file() and
            path.stat().st_uid == os.getuid() and path.stat().st_nlink == 1, "Unsafe deployment state file")
    data = json.loads(path.read_text())
    return data.get("theme", "f40"), data.get("palette", "fixed"), data.get("wallpaper")


def island_values(appearance):
    # Match Settings.styleOverride / panelStyleOverride and Island.qml.
    profile = component(appearance, "island")
    style, panel = profile["style"], appearance["panel"]
    compositor = component(appearance, "hyprland")["style"]
    overrides = appearance["overrides"]
    local = overrides["components"].get("island", {}).get("style", [])
    def override(key):
        return key in local or key in overrides["style"]
    def panel_override(key, panel_key):
        return key in local or (panel_key not in overrides["panel"] and key in overrides["style"])
    return {
        "colors": profile["colors"], "style": style,
        "blurEnabled": all(component(appearance, name)["style"]["blurEnabled"]
                           for name in ("hyprland", "panel", "island")),
        "blurSize": compositor["blurSize"], "blurPasses": compositor["blurPasses"],
        "corner": min(panel["height"] / 2, style["radius"] if override("radius") else panel["height"] / 2),
        "opacity": style["backgroundOpacity"] if panel_override("backgroundOpacity", "opacity") else panel["opacity"],
        "clockPixels": max(1, min(panel["height"] - 2, style["terminalFontSize"] * 1.3
                                  if panel_override("terminalFontSize", "clockFontPixels") else panel["clockFontPixels"])),
        "outline": style["borderWidth"] if override("borderWidth") else 0,
    }


def build(root, home):
    theme, palette, wallpaper = selection(home)
    assets = wallpapers(root)
    appearance = resolve_appearance(root, theme, palette, wallpaper, assets)
    # Embed only validated data as JSON strings (not executable user theme QML).
    def literal(value):
        return json.dumps(json.dumps(value, ensure_ascii=True, sort_keys=True))
    qml = ("import QtQuick\nQtObject {\n"
           f"    readonly property var data: JSON.parse({literal(appearance)})\n"
           f"    readonly property var island: JSON.parse({literal(island_values(appearance))})\n"
           "}\n")
    result = {name: (root / "linux/sddm" / name).read_bytes() for name in FILES}
    for name in ("IslandBackground.qml", "PasswordBackdrop.qml"):
        result[name] = (root / "linux/quickshell/components" / name).read_bytes()
    result["Appearance.qml"] = qml.encode()
    result["wallpaper.webp"] = assets[appearance["wallpaperId"]]
    return result


def theme_name(files):
    digest = hashlib.sha256()
    for name, content in sorted(files.items()):
        digest.update(name.encode() + b"\0" + hashlib.sha256(content).digest())
    return "configs-lock-" + digest.hexdigest()[:20]


def root_owned(path, directory=False):
    entry = path.lstat()
    require(entry.st_uid == 0 and not entry.st_mode & 0o022 and
            (stat.S_ISDIR(entry.st_mode) if directory else stat.S_ISREG(entry.st_mode)),
            f"Unsafe system path: {path}")


def current_config():
    if not CONFIG.exists() and not CONFIG.is_symlink():
        return None
    root_owned(CONFIG)
    value = CONFIG.read_text()
    require(value.startswith(MARKER) and re.fullmatch(r"\[Theme\]\nCurrent=(configs-lock-[0-9a-f]{20})\n",
                                                      value[len(MARKER):]), "Refusing to replace unowned SDDM configuration")
    return value


def check_config_conflicts(legacy=Path("/etc/sddm.conf")):
    # SDDM reads /etc/sddm.conf last; later drop-ins can override this selection.
    paths = sorted(CONFIG_DIR.glob("*.conf")) + [legacy]
    for path in paths:
        if path == CONFIG or not path.exists():
            continue
        parser = configparser.ConfigParser(interpolation=None, strict=False)
        parser.optionxform = str
        parser.read_string(path.read_text())
        # Refuse explicit nonstandard ThemeDir in any local file, and higher-priority Current.
        require(not parser.get("Theme", "ThemeDir", fallback="").strip() or
                parser.get("Theme", "ThemeDir").strip().rstrip("/") == str(THEMES),
                f"Custom ThemeDir in {path}; review manually")
        if path.name > CONFIG.name or path == legacy:
            require(not parser.has_option("Theme", "Current"),
                    f"Theme selection in {path} overrides {CONFIG}; review manually")


def sudo(*args, capture=False):
    return subprocess.run(["sudo", *map(str, args)], check=True, text=True,
                          stdout=subprocess.PIPE if capture else None).stdout


def write_files(directory, files):
    for name, content in files.items():
        (directory / name).write_bytes(content)


def verify_directory(destination, files):
    root_owned(destination, directory=True)
    require(set(p.name for p in destination.iterdir()) == set(files), "Unexpected managed theme contents")
    for filename, content in files.items():
        path = destination / filename
        root_owned(path)
        require(path.read_bytes() == content, f"Existing theme differs: {path}")


def verify(files):
    root_owned(THEMES, directory=True)
    root_owned(CONFIG_DIR, directory=True)
    check_config_conflicts()
    name = theme_name(files)
    require(current_config() == MARKER + f"[Theme]\nCurrent={name}\n",
            "Selected SDDM theme differs from committed appearance; run --apply")
    verify_directory(THEMES / name, files)
    print(f"Verified root-owned SDDM selection and assets: {THEMES / name}")


def publish(files):
    root_owned(THEMES, directory=True)
    root_owned(CONFIG_DIR.parent, directory=True)
    if not CONFIG_DIR.exists() and not CONFIG_DIR.is_symlink():
        sudo("install", "-d", "-m", "0755", CONFIG_DIR)
    root_owned(CONFIG_DIR, directory=True)
    previous = current_config()
    check_config_conflicts()
    name = theme_name(files)
    destination = THEMES / name
    with tempfile.TemporaryDirectory(prefix="configs-sddm-") as temp:
        source = Path(temp)
        write_files(source, files)
        if destination.exists() or destination.is_symlink():
            verify_directory(destination, files)
        else:
            stage = Path(sudo("mktemp", "-d", str(THEMES / ".configs-lock-XXXXXXXX"), capture=True).strip())
            require(stage.parent == THEMES and stage.name.startswith(".configs-lock-"), "Invalid staging path")
            try:
                for filename in files:
                    sudo("install", "-o", "root", "-g", "root", "-m", "0644", source / filename, stage / filename)
                sudo("chmod", "0755", stage)
                sudo("mv", "-T", "--", stage, destination)
            finally:
                if stage.exists():
                    sudo("rm", "-rf", "--", stage)
        verify_directory(destination, files)
        # New theme is complete before changing Current; the old version stays available.
        content = MARKER + f"[Theme]\nCurrent={name}\n"
        if previous != content:
            (source / "selection.conf").write_text(content)
            stage = Path(sudo("mktemp", str(CONFIG_DIR / ".configs-lock-XXXXXXXX"), capture=True).strip())
            require(stage.parent == CONFIG_DIR and stage.name.startswith(".configs-lock-"), "Invalid config staging path")
            try:
                sudo("install", "-o", "root", "-g", "root", "-m", "0644", source / "selection.conf", stage)
                require(current_config() == previous, "SDDM theme selection changed during installation")
                sudo("mv", "-T", "--", stage, CONFIG)
            finally:
                if stage.exists():
                    sudo("rm", "--", stage)
    verify(files)
    print(f"SDDM theme: {destination}")
    print("No service restarted. Remove the managed drop-in with --rollback to restore the previous configuration.")
    return destination


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    modes = parser.add_mutually_exclusive_group()
    modes.add_argument("--apply", action="store_true")
    modes.add_argument("--verify", action="store_true", help="Check the selected system theme against committed appearance")
    modes.add_argument("--preview", action="store_true", help="Open SDDM test mode without selecting any system theme")
    modes.add_argument("--rollback", action="store_true", help="Remove only the managed theme selection")
    args = parser.parse_args()
    try:
        require(os.geteuid() != 0, "Run as your normal user; only installation uses sudo")
        if args.rollback:
            if current_config() is not None:
                root_owned(CONFIG_DIR, directory=True)
                sudo("rm", "--", CONFIG)
            print("Previous SDDM configuration restored for the next greeter; no service restarted.")
            return 0
        files = build(ROOT, Path.home())
        if args.preview:
            greeter = shutil.which("sddm-greeter-qt6")
            require(greeter, "Qt 6 SDDM greeter is missing")
            with tempfile.TemporaryDirectory(prefix="configs-sddm-preview-") as temp:
                write_files(Path(temp), files)
                subprocess.run([greeter, "--test-mode", "--theme", temp], check=True)
        elif args.verify:
            verify(files)
        elif args.apply:
            require(shutil.which("sddm-greeter-qt6"), "Qt 6 SDDM greeter is missing")
            publish(files)
        else:
            print(f"Plan: {THEMES / theme_name(files)}; select using {CONFIG}; no service restart.")
        return 0
    except (OSError, ValueError, KeyError, TypeError, configparser.Error, subprocess.SubprocessError) as exc:
        print(f"SDDM theme: {exc}", file=sys.stderr)
        return 1


if __name__ == "__main__":
    sys.exit(main())

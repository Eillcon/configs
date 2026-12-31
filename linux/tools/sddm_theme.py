"""Resolve committed appearance as the user; publish through a fixed root-owned helper."""
import argparse
import configparser
import json
import hashlib
import os
from pathlib import Path
import shutil
import stat
import subprocess
import sys
import tempfile
import uuid

from resolve import ROOT, require
sys.path.insert(0, str(ROOT / "linux"))
from appearance.generate import component, resolve_appearance, wallpapers

import sddm_sync as publisher

FILES = publisher.STATIC[:5]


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


def static_files(root):
    result = {name: (root / "linux/sddm" / name).read_bytes() for name in FILES}
    for name in ("IslandBackground.qml", "PasswordBackdrop.qml"):
        result[name] = (root / "linux/quickshell/components" / name).read_bytes()
    return result


def committed_appearance(root, home):
    """Read the exact deployed appearance and wallpaper, not mutable preview/source data."""
    import deploy
    theme, palette, wallpaper = selection(home)
    directory = deploy.state_path(home)
    require(not deploy.state_file(directory / "pending.json").exists(), "Interrupted deployment; recover first")
    state = deploy.read_json(directory / "state.json") or {}
    if not state.get("hashes"):
        # Initial system installation precedes the first home deployment.
        assets = wallpapers(root)
        resolved = resolve_appearance(root, theme, palette, wallpaper, assets)
        return resolved, assets[resolved["wallpaperId"]]
    def committed_bytes(target):
        data = deploy.safe_target(home, target).read_bytes()
        require(deploy.digest(data) == state["hashes"].get(target),
                f"Committed appearance file differs: {target}; run csync")
        return data
    resolved = json.loads(committed_bytes(".config/personal-desktop/appearance/active.json"))
    from appearance.generate import identifier
    wallpaper_id = identifier(resolved["wallpaperId"])
    return resolved, committed_bytes(f".local/share/wallpapers/{wallpaper_id}.webp")


def build_request(root, home):
    resolved, wallpaper = committed_appearance(root, home)
    island = island_values(resolved)
    # Send only the tokens used by the trusted greeter, not executable QML,
    # arbitrary configuration, paths, or unrelated application settings.
    appearance = {"colors": {key: resolved["colors"][key] for key in publisher.COLORS},
                  "style": {key: resolved["style"][key] for key in publisher.STYLE},
                  "panel": {key: resolved["panel"][key] for key in publisher.PANEL}}
    island = {**{key: island[key] for key in publisher.ISLAND},
              "colors": {key: island["colors"][key] for key in ("background", "border", "text")},
              "style": {"fontMono": island["style"]["fontMono"]}}
    static = static_files(root)
    files = {**static, "Appearance.qml": publisher.appearance_qml(appearance, island),
             "wallpaper.webp": wallpaper}
    request = {"appearance": appearance, "island": island,
               "wallpaper": hashlib.sha256(wallpaper).hexdigest(),
               "expected": publisher.theme_name(files)}
    publisher.validate_data(appearance, island)
    return request, files


def build(root, home):
    return build_request(root, home)[1]


def sudo(*args, capture=False):
    return subprocess.run(["sudo", *map(str, args)], check=True, text=True,
                          stdout=subprocess.PIPE if capture else sys.stderr).stdout


def helper_sources(root):
    # Admin-approved images only; ordinary GUI changes select their digest.
    # This prevents unprivileged uploads of arbitrary image data to the greeter.
    images = {"wallpaper-" + hashlib.sha256(data).hexdigest() + ".webp": data
              for data in wallpapers(root).values()}
    return {"publish": (root / "linux/tools/sddm_sync.py").read_bytes(), **static_files(root), **images}


def helper_ready(root):
    try:
        publisher.root_chain(publisher.INSTALL_DIR)
        for name, content in helper_sources(root).items():
            path = publisher.INSTALL_DIR / name
            publisher.root_owned(path)
            if path.read_bytes() != content:
                return False
        return os.access(publisher.HELPER, os.X_OK)
    except (ValueError, OSError):
        return False


def policy(uid):
    # sudoers "" means exactly zero command arguments; NOSETENV prevents
    # setting arbitrary runtime environment options. Only this account can run it.
    return (f"# configs: managed SDDM data publisher\n"
            f"#{uid} ALL=(root) NOPASSWD: NOSETENV: {publisher.HELPER} \"\"\n")


def install_sync(root):
    """Explicit administrator step for initial installation or trusted code changes."""
    require(os.geteuid() != 0, "Run as your normal user")
    require(shutil.which("sddm-greeter-qt6"), "Qt 6 SDDM greeter is missing")
    uid = os.getuid()
    print("Installing root-owned SDDM publisher and account-specific sudo rule (administrator approval).", file=sys.stderr)
    for directory in (publisher.INSTALL_DIR, publisher.CONFIG_DIR):
        if not directory.exists() and not directory.is_symlink():
            ancestor = directory.parent
            while not ancestor.exists() and not ancestor.is_symlink():
                ancestor = ancestor.parent
            publisher.root_chain(ancestor)
            sudo("install", "-d", "-o", "root", "-g", "root", "-m", "0755", directory)
        publisher.root_chain(directory)
    # Only the fixed greeter templates/helper and validated wallpaper catalog
    # are installed with admin authority. The helper cannot read the repository.
    with tempfile.TemporaryDirectory(prefix="configs-sddm-install-") as temporary:
        source = Path(temporary)
        for name, content in helper_sources(root).items():
            path = source / name
            path.write_bytes(content)
            stage = publisher.INSTALL_DIR / (".install-" + uuid.uuid4().hex)
            try:
                sudo("install", "-o", "root", "-g", "root", "-m",
                     "0755" if name == "publish" else "0644", path, stage)
                sudo("mv", "-T", "--", stage, publisher.INSTALL_DIR / name)
            finally:
                if stage.exists():
                    sudo("rm", "-f", "--", stage)
        require(helper_ready(root), "Root-owned SDDM publisher installation did not verify")
        local_rule = source / "sudoers"
        local_rule.write_text(policy(uid))
        # Dot in temporary name excludes it from sudoers.d scanning. Validate
        # the installed root-owned copy before selecting it atomically.
        final = Path(f"/etc/sudoers.d/90-configs-sddm-{uid}")
        stage = final.with_name("." + final.name + "." + uuid.uuid4().hex)
        sudo("install", "-o", "root", "-g", "root", "-m", "0440", local_rule, stage)
        try:
            sudo("visudo", "-cf", stage)
            sudo("mv", "-T", "--", stage, final)
        finally:
            sudo("rm", "-f", "--", stage)


def verify(files):
    publisher.verify(files)
    print(f"Verified root-owned SDDM selection and assets: {publisher.THEMES / publisher.theme_name(files)}")


def sync_committed(root, home, *, provision=False, force=False):
    """Called after deployment commits; no interactive sudo in GUI operations."""
    require(shutil.which("sddm-greeter-qt6"), "Qt 6 SDDM greeter is missing; run the installer")
    request, files = build_request(root, home)
    if provision and not helper_ready(root):
        install_sync(root)
        force = True
    if not force:
        try:
            publisher.verify(files)
            return  # No root call or asset rewrite if already current.
        except (ValueError, OSError, configparser.Error):
            pass
    require(helper_ready(root), "SDDM publisher/catalog not installed or outdated; run python3 linux/tools/sddm_theme.py --install-sync")
    result = subprocess.run(["sudo", "-n", "--", str(publisher.HELPER)],
                            input=json.dumps(request, separators=(",", ":")).encode(),
                            stdout=subprocess.PIPE, stderr=subprocess.PIPE, timeout=30)
    require(result.returncode == 0, result.stderr.decode(errors="replace").strip() or
            "SDDM publisher refused request; run --install-sync from the repository")
    publisher.verify(files)
    print(f"SDDM theme synchronised: {publisher.theme_name(files)} (no restart)", file=sys.stderr)


def write_files(directory, files):
    for name, content in files.items():
        (directory / name).write_bytes(content)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    modes = parser.add_mutually_exclusive_group()
    modes.add_argument("--apply", action="store_true")
    modes.add_argument("--install-sync", action="store_true", help="Install/upgrade the trusted publisher and synchronise (administrator approval)")
    modes.add_argument("--verify", action="store_true", help="Check the selected system theme against committed appearance")
    modes.add_argument("--preview", action="store_true", help="Open SDDM test mode without selecting any system theme")
    modes.add_argument("--rollback", action="store_true", help="Remove only the managed theme selection")
    args = parser.parse_args()
    try:
        require(os.geteuid() != 0, "Run as your normal user; only installation uses sudo")
        if args.rollback:
            if publisher.current_config() is not None:
                publisher.root_chain(publisher.CONFIG_DIR)
                sudo("rm", "--", publisher.CONFIG)
            print("Previous SDDM configuration restored for the next greeter; no service restarted.")
            return 0
        if args.install_sync or args.apply:
            require(shutil.which("sddm-greeter-qt6"), "Qt 6 SDDM greeter is missing")
            if args.install_sync:
                install_sync(ROOT)
            sync_committed(ROOT, Path.home(), provision=args.apply, force=args.install_sync)
            return 0
        files = build(ROOT, Path.home())
        if args.preview:
            greeter = shutil.which("sddm-greeter-qt6")
            require(greeter, "Qt 6 SDDM greeter is missing")
            with tempfile.TemporaryDirectory(prefix="configs-sddm-preview-") as temp:
                write_files(Path(temp), files)
                subprocess.run([greeter, "--test-mode", "--theme", temp], check=True)
        elif args.verify:
            require(helper_ready(ROOT), "Trusted SDDM publisher/catalog differs; run --install-sync")
            verify(files)
        else:
            print(f"Plan: {publisher.THEMES / publisher.theme_name(files)}; select using {publisher.CONFIG}; no service restart.")
        return 0
    except (OSError, ValueError, KeyError, TypeError, configparser.Error, subprocess.SubprocessError) as exc:
        print(f"SDDM theme: {exc}", file=sys.stderr)
        return 1


if __name__ == "__main__":
    sys.exit(main())

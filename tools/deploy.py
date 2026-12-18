"""Preview or apply the resolved personal desktop through Chezmoi."""
import argparse
import json
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile

from resolve import ROOT, resolve
from shortcuts import load_shortcuts

sys.path.insert(0, str(ROOT / "linux/appearance"))
from generate import MODES, THEMES, adapters, resolve_appearance


def xdg(variable, fallback):
    value = os.environ.get(variable)
    return Path(value) if value and Path(value).is_absolute() else Path.home() / fallback


def write_json(path, value):
    """Atomically replace our own local configuration."""
    path.parent.mkdir(parents=True, exist_ok=True)
    with tempfile.NamedTemporaryFile(mode="w", dir=path.parent, delete=False) as stream:
        temporary = Path(stream.name)
        try:
            json.dump(value, stream, indent=2)
            stream.write("\n")
            stream.close()
            temporary.replace(path)
        finally:
            temporary.unlink(missing_ok=True)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--profile", help="Choose or change the local hardware profile")
    parser.add_argument("--theme", choices=THEMES, help="Choose the bundled wallpaper/theme")
    parser.add_argument("--palette", choices=MODES, help="Use fixed or wallpaper-generated colours")
    modes = parser.add_mutually_exclusive_group()
    modes.add_argument("--apply", action="store_true", help="Apply changes and remember profile")
    modes.add_argument("--dry-run", action="store_true", help="Preview only (default)")
    modes.add_argument("--verify", action="store_true", help="Check deployed files")
    args = parser.parse_args()
    config_dir = xdg("XDG_CONFIG_HOME", ".config")
    state_dir = xdg("XDG_STATE_HOME", ".local/state")
    config = config_dir / "chezmoi/personal-desktop.json"
    state = state_dir / "personal-desktop/chezmoi.boltdb"
    try:
        if os.geteuid() == 0:
            raise ValueError("Run as your desktop user, without sudo")
        saved = json.loads(config.read_text())["data"] if config.is_file() else {}
        profile = args.profile or saved.get("profile")
        if not profile:
            raise ValueError("Select a profile first with --profile desktop, laptop or vm")
        theme = args.theme or saved.get("theme", "f40")
        palette = args.palette or saved.get("palette", "fixed")
        plan = resolve(ROOT, profile)
        shortcut_registry = load_shortcuts(ROOT)
        appearance = resolve_appearance(ROOT, theme, palette)
        rendered = adapters(ROOT, appearance, plan["selected"])
        chezmoi = shutil.which("chezmoi")
        if not chezmoi:
            raise ValueError("Chezmoi is required (install the chezmoi package)")
        print(f"Profile: {profile} | Theme: {theme} ({palette})", file=sys.stderr, flush=True)
        with tempfile.TemporaryDirectory(prefix="desktop-sync-") as directory:
            work = Path(directory)
            # Persist only selections; recalculate all effective data every run.
            runtime = work / "chezmoi.json"
            write_json(runtime, {"data": {"profile": profile, "plan": plan,
                                         "appearance": appearance, "appearanceAdapters": rendered,
                                         "shortcutRegistry": shortcut_registry}})
            if args.apply:
                state.parent.mkdir(parents=True, exist_ok=True)
                db = state
            else:
                db = work / "chezmoi.boltdb"
                if state.is_file():
                    shutil.copyfile(state, db)
            command = [chezmoi, "--config", str(runtime),
                       "--source", str(ROOT / "chezmoi"),
                       "--destination", str(Path.home()),
                       "--persistent-state", str(db)]
            action = "apply" if args.apply else "verify" if args.verify else "diff"
            subprocess.run([*command, action], check=True)
            if args.apply:
                subprocess.run([*command, "verify"], check=True)
                write_json(config, {"data": {"profile": profile, "theme": theme, "palette": palette}})
                print("Profile and theme saved; configuration applied.", file=sys.stderr)
                if os.environ.get("WAYLAND_DISPLAY") and os.environ.get("HYPRLAND_INSTANCE_SIGNATURE"):
                    # The files are already deployed and verified. Report a runtime
                    # failure separately; a new session will retry the wallpaper.
                    try:
                        subprocess.run(["hyprctl", "reload"], check=True, timeout=10)
                        errors = subprocess.check_output(["hyprctl", "configerrors"], text=True, timeout=10)
                        if errors.strip():
                            raise ValueError(errors.strip())
                        subprocess.run([str(Path.home() / ".local/bin/personal-wallpaper"), theme],
                                       check=True, timeout=15)
                    except (OSError, ValueError, subprocess.SubprocessError) as exc:
                        raise ValueError(f"Files applied, but session refresh failed: {exc}") from exc
        return 0
    except (ValueError, KeyError, TypeError, OSError, subprocess.SubprocessError) as exc:
        print(f"Deployment error: {exc}", file=sys.stderr)
        return 1


if __name__ == "__main__":
    sys.exit(main())

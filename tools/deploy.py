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
        profile = args.profile
        if profile is None:
            if not config.is_file():
                raise ValueError("Select a profile first with --profile desktop, laptop or vm")
            profile = json.loads(config.read_text())["data"]["profile"]
        plan = resolve(ROOT, profile)
        chezmoi = shutil.which("chezmoi")
        if not chezmoi:
            raise ValueError("Chezmoi is required (install the chezmoi package)")
        print(f"Profile: {profile}", file=sys.stderr, flush=True)
        with tempfile.TemporaryDirectory(prefix="desktop-sync-") as directory:
            work = Path(directory)
            # Only the profile is persisted. Recalculate all effective data every run.
            runtime = work / "chezmoi.json"
            write_json(runtime, {"data": {"profile": profile, "plan": plan}})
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
                write_json(config, {"data": {"profile": profile}})
                print("Profile saved and configuration applied.", file=sys.stderr)
        return 0
    except (ValueError, KeyError, TypeError, OSError, subprocess.CalledProcessError) as exc:
        print(f"Deployment error: {exc}", file=sys.stderr)
        return 1


if __name__ == "__main__":
    sys.exit(main())

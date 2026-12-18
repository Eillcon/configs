"""Apply a theme through the same Chezmoi deployment mechanism as sync.sh."""
import argparse
from pathlib import Path
import subprocess
import sys

from generate import MODES, THEMES

ROOT = Path(__file__).resolve().parents[2]


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("theme", choices=THEMES)
    parser.add_argument("--palette", choices=MODES)
    parser.add_argument("--dry-run", action="store_true")
    args = parser.parse_args()
    command = [sys.executable, str(ROOT / "tools/deploy.py"), "--theme", args.theme,
               "--dry-run" if args.dry_run else "--apply"]
    if args.palette:
        command += ["--palette", args.palette]
    return subprocess.call(command)


if __name__ == "__main__":
    sys.exit(main())

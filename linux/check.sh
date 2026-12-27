#!/usr/bin/env bash
set -euo pipefail
cd -- "$(dirname -- "${BASH_SOURCE[0]}")"
export PYTHONDONTWRITEBYTECODE=1
if [[ ${1:-} == --require-chezmoi ]]; then
    command -v chezmoi >/dev/null || { echo "Real Chezmoi required for deployment gate" >&2; exit 1; }
    command -v Hyprland >/dev/null || { echo "Real Hyprland required for compositor gate" >&2; exit 1; }
    for tool in foot magick awww awww-daemon qs; do command -v "$tool" >/dev/null || { echo "$tool required for appearance gate" >&2; exit 1; }; done
    [[ $EUID != 0 ]] || { echo "Run as an unprivileged user" >&2; exit 1; }
    shift
fi
[[ $# == 0 ]] || { echo "Usage: $0 [--require-chezmoi]" >&2; exit 2; }
python3 tools/resolve.py --all >/dev/null
python3 -m unittest discover -s tests -v

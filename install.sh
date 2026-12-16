#!/usr/bin/env bash
set -euo pipefail
cd -- "$(dirname -- "$0")"
if ! command -v python3 >/dev/null; then
  if [[ ${1:-} == --apply ]] && command -v pacman >/dev/null; then
    sudo pacman -Syu --needed python
  else
    printf '%s\n' 'Python 3.11+ required to plan. On Arch: sudo pacman -Syu --needed python' >&2
    exit 1
  fi
fi
exec python3 tools/desktopctl.py install "$@"

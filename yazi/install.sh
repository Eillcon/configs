#!/usr/bin/env bash
set -euo pipefail
(( EUID != 0 )) || { echo "Run as your regular user." >&2; exit 1; }
sudo pacman -Syu --needed yazi
if [[ -x $HOME/.local/bin/theme ]]; then
    "$(dirname -- "${BASH_SOURCE[0]}")/enable-theme.sh"
else
    echo "Yazi installed; desktop theme integration can be enabled after Linux bootstrap."
fi

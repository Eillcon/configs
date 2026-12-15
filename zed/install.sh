#!/usr/bin/env bash
set -euo pipefail
if (( EUID == 0 )); then
    echo 'Run as your regular user.' >&2
    exit 1
fi
sudo pacman -Syu --needed zed
"$(dirname -- "${BASH_SOURCE[0]}")/link-configs.sh"

#!/usr/bin/env bash
set -euo pipefail
cd -- "$(dirname -- "$0")"
bash -n install.sh sync.sh check.sh
python3 -m unittest discover -s tests -v
python3 tools/desktopctl.py check

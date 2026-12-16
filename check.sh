#!/usr/bin/env bash
set -euo pipefail
cd -- "$(dirname -- "$0")"
for file in install.sh sync.sh check.sh tools/*.sh tools/desktopctl tests/*.sh; do bash -n "$file"; done
./tests/source-check.sh

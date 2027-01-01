#!/usr/bin/env bash
# Reconcile the selected personal desktop on an existing CachyOS installation.
set -euo pipefail
directory="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
if (( EUID == 0 )); then
    echo "Run as your normal user, not root." >&2
    exit 1
fi
command -v python3 >/dev/null || { echo "Python 3.11+ required. Install it through CachyOS first." >&2; exit 1; }
pull=false
readonly_mode=false
forward=()
for arg in "$@"; do
    case "$arg" in
        --pull) pull=true ;;
        --dry-run|--verify|--help|-h) readonly_mode=true; forward+=("$arg") ;;
        *) forward+=("$arg") ;;
    esac
done
if $pull; then
    ! $readonly_mode || { echo "--pull requires apply" >&2; exit 2; }
    git -C "$directory/.." pull --ff-only
fi
exec python3 "$directory/tools/install.py" "${forward[@]}"

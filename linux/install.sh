#!/usr/bin/env bash
# Standalone reconciliation entry point for an existing CachyOS desktop.
set -euo pipefail
directory="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
if (( EUID == 0 )); then
    echo "Run as your normal user, not root." >&2
    exit 1
fi
# Pull only when requested; never reset/stash local changes. Read-only modes
# and help cannot update the checkout.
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
set -- "${forward[@]}"
command -v python3 >/dev/null || { echo "Python 3 is required; install it through CachyOS first." >&2; exit 1; }
exec python3 "$directory/tools/install.py" "$@"

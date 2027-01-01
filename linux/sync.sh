#!/usr/bin/env bash
set -euo pipefail
directory="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
(( EUID != 0 )) || { echo "Run as your normal user." >&2; exit 1; }
args=(sync --shell-only)
mode=
for arg in "$@"; do
    case "$arg" in
        --home) ;;
        --apply|--dry-run)
            [[ -z $mode ]] || { echo "Choose one mode." >&2; exit 2; }
            mode=$arg ;;
        --help|-h) echo "Usage: sync.sh [--home] [--apply|--dry-run]"; exit 0 ;;
        *) echo "Unsupported argument: $arg" >&2; exit 2 ;;
    esac
done
[[ $mode == --apply ]] || args+=(--dry-run)
cd "$directory/impasto"
exec ./setup "${args[@]}"

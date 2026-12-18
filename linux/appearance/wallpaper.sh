#!/usr/bin/env bash
# Set the selected bundled wallpaper. Reuse the session's existing daemon.
set -euo pipefail
case "${1:-}" in
    f40|iss|pantheon) wallpaper="$HOME/.local/share/wallpapers/$1.webp" ;;
    *) printf 'Usage: personal-wallpaper {f40|iss|pantheon}\n' >&2; exit 2 ;;
esac
test -r "$wallpaper"
if ! awww query >/dev/null 2>&1; then
    awww-daemon </dev/null >/dev/null 2>&1 &
    for ((attempt=0; attempt<50; attempt++)); do
        if awww query >/dev/null 2>&1; then break; fi
        sleep 0.1
    done
fi
awww img --transition-type none "$wallpaper"

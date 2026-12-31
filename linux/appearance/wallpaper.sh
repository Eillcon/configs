#!/usr/bin/env bash
# Called by Hyprland startup or explicit post-deployment refresh. No shell daemon.
set -euo pipefail
: "${XDG_RUNTIME_DIR:?No runtime directory}" "${WAYLAND_DISPLAY:?No Wayland session}"
[[ "$WAYLAND_DISPLAY" =~ ^[a-zA-Z0-9_.-]+$ ]] || { echo "Unsupported Wayland display" >&2; exit 1; }
[[ -d "$XDG_RUNTIME_DIR" && -O "$XDG_RUNTIME_DIR" && ! -L "$XDG_RUNTIME_DIR" ]] || exit 1
umask 077
exec 9>"$XDG_RUNTIME_DIR/configs-wallpaper-$WAYLAND_DISPLAY.lock"
flock -w 35 9
logger -t configs-startup "Wallpaper setup started" || true
wallpaper=$(python3 - "$HOME" <<'PY'
import json, pathlib, re, sys
home = pathlib.Path(sys.argv[1])
state = json.loads((home / ".config/personal-desktop/appearance/active.json").read_text())
path = state["wallpaper"]
if not re.fullmatch(r"\.local/share/wallpapers/[a-z][a-z0-9-]{0,63}\.webp", path):
    raise SystemExit("Invalid deployed wallpaper path")
p = home / path
if not p.is_file() or p.is_symlink() or p.resolve() != p:
    raise SystemExit("Invalid deployed wallpaper file")
print(p)
PY
)
if ! timeout 2 awww query >/dev/null 2>&1; then
    log=$(mktemp "$XDG_RUNTIME_DIR/configs-awww-$WAYLAND_DISPLAY.XXXXXX")
    nohup awww-daemon </dev/null >"$log" 2>&1 9>&- &
    pid=$!
    ready=0
    for ((attempt=0; attempt<25; attempt++)); do
        if timeout 1 awww query >/dev/null 2>&1; then ready=1; break; fi
        if ! kill -0 "$pid" 2>/dev/null; then break; fi
        sleep 0.1
    done
    if [[ $ready != 1 ]]; then
        kill "$pid" 2>/dev/null || true
        echo "awww did not become ready; see $log" >&2
        exit 1
    fi
fi
timeout 15 awww img --transition-type none "$wallpaper"
logger -t configs-startup "Wallpaper image submitted" || true

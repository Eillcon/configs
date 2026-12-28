#!/usr/bin/env bash
# Temporary shell-only test; never deploys into real home or changes compositor.
set -euo pipefail
root="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
: "${WAYLAND_DISPLAY:?Run inside the existing Hyprland VM session}" "${HYPRLAND_INSTANCE_SIGNATURE:?Hyprland session required}" "${XDG_RUNTIME_DIR:?No runtime dir}"
[[ -O "$XDG_RUNTIME_DIR" && -d "$XDG_RUNTIME_DIR" && ! -L "$XDG_RUNTIME_DIR" ]]
for cmd in noctalia qs python3 timeout pgrep flock; do command -v "$cmd" >/dev/null || { echo "Missing $cmd"; exit 1; }; done
version="$(noctalia --version)"
[[ "$version" =~ (^|[^0-9])5\.8\.0([^0-9]|$) ]] || { echo "Expected Noctalia 5.8.0; found $version. Stop and review version compatibility."; exit 1; }
personal="$HOME/.config/quickshell/personal"
session="$personal/session.sh"
[[ -f "$session" ]] || { echo "Current personal shell not deployed; stop here."; exit 1; }
exec 9>"$XDG_RUNTIME_DIR/configs-noctalia-trial.lock"
flock -n 9 || { echo "A trial is already running"; exit 1; }
if pgrep -u "$(id -u)" -x noctalia >/dev/null; then echo "Noctalia already running; stop it separately."; exit 1; fi
timeout 3 qs ipc -p "$personal" call desktop status >/dev/null || { echo "Personal shell not active. Start your current configs desktop before trial."; exit 1; }
umask 077
tmp="$(mktemp -d "$XDG_RUNTIME_DIR/configs-noctalia.XXXXXXXX")"
restore=0
child=""
cleanup() {
    rc=$?
    trap - EXIT INT TERM
    if [[ -n "$child" ]]; then
        kill "$child" 2>/dev/null || true
        wait "$child" 2>/dev/null || true
    fi
    if (( restore )); then
        if ! bash "$session" start 9>&-; then
            echo "Personal shell restart failed. Run: bash ~/.config/quickshell/personal/session.sh start" >&2
            rc=1
        fi
    fi
    rm -rf -- "$tmp"
    exit "$rc"
}
trap cleanup EXIT
trap 'exit 130' INT
trap 'exit 143' TERM
export NOCTALIA_CONFIG_HOME="$tmp/config" NOCTALIA_STATE_HOME="$tmp/state" NOCTALIA_DATA_HOME="$tmp/data"
mkdir -p "$NOCTALIA_CONFIG_HOME" "$NOCTALIA_STATE_HOME" "$NOCTALIA_DATA_HOME"
python3 "$root/render.py" --output "$NOCTALIA_CONFIG_HOME/noctalia" "$@"
noctalia config validate "$NOCTALIA_CONFIG_HOME/noctalia"
echo "This is a VM-only preview. Noctalia lock, clipboard history, wallpaper ownership, app templates and plugins are disabled. Do not suspend or lock during the test."
echo "Ctrl+C in this terminal restores the current personal shell."
restore=1
bash "$session" stop
noctalia 9>&- &
child=$!
wait "$child"

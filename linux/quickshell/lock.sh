#!/usr/bin/env bash
# Standalone locker. Keep an idle process warm, never terminate a secure lock.
set -u
runtime="${XDG_RUNTIME_DIR:?Missing runtime directory}"
display="${WAYLAND_DISPLAY:?Missing Wayland display}"
dir="$HOME/.config/quickshell/personal"
config="$dir/lock-trial.qml"
ipc() {
    timeout 1 qs ipc -p "$config" call locker "$1" "$display" 2>/dev/null
}
if [[ "${1:-}" == "--retire" ]]; then
    ipc retireIdle >/dev/null || true
    exit 0
fi
if [[ "${1:-}" == "--preload" ]]; then
    # Separate preload guard: a startup/refresh in flight must not drop a lock request.
    exec 8>"$runtime/personal-lock-$display.preload"
    flock -n 8 || exit 0
    command -v qs >/dev/null && [[ -r "$config" ]] || exit 1
    expected=$(sed -nE 's/^[[:space:]]*readonly property string codeRevision: "([a-f0-9]{64})"$/\1/p' "$dir/core/Settings.qml")
    [[ -n "$expected" ]] || exit 1
    if current=$(ipc revision) && [[ -n "$current" ]]; then
        [[ "$current" == "$expected" ]] && exit 0
        # A daemon with a pending/secure lock rejects retirement. Don't kill it.
        [[ "$(ipc retireIdle)" == true ]] || exit 0
        for ((i=0; i<10; i++)); do
            [[ -z "$(ipc revision)" ]] && break
            sleep 0.1
        done
    fi
    CONFIGS_LOCK_PRELOAD=1 timeout 12 qs -n -d -p "$config" 8>&- || exit 1
    exit 0
fi
[[ -z "${1:-}" || "${1:-}" == "--fallback" ]] || exit 2
exec 9>"$runtime/personal-lock-$display.guard"
flock -n 9 || exit 0
if pgrep -u "$(id -u)" -x hyprlock >/dev/null; then
    exit 0
fi
if [[ "${1:-}" == "--fallback" ]]; then
    exec hyprlock
fi
if command -v qs >/dev/null && [[ -r "$config" ]]; then
    # The IPC acknowledges the request; confirm the compositor's secure state.
    # A serial remembers confirmation even if the user unlocks very quickly.
    if serial=$(ipc request) && [[ "$serial" =~ ^[1-9][0-9]*$ ]]; then
        deadline=$((SECONDS + 3))
        while (( SECONDS < deadline )); do
            if secured=$(ipc secured) && [[ "$secured" =~ ^[0-9]+$ ]] && (( secured >= serial )); then
                exit 0
            fi
            sleep 0.1
        done
        # Do not kill the pending locker. The compositor still arbitrates
        # session-lock ownership if the retained recovery locker is attempted.
        exec hyprlock
    fi
    # No ready daemon (for example, an early boot request): preserve the cold path.
    CONFIGS_LOCK_PRELOAD=0 qs -p "$config" && exit 0
fi
exec hyprlock

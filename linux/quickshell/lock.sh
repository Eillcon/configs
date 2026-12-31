#!/usr/bin/env bash
# One locker per graphical session. Never terminate a running locker.
set -u
runtime="${XDG_RUNTIME_DIR:?Missing runtime directory}"
# Migration only: the previous revision exposed a guarded idle-retirement IPC.
# A secure, requested or authenticating legacy locker refuses this call.
if [[ "${1:-}" == "--retire" ]]; then
    timeout 1 qs ipc -p "$HOME/.config/quickshell/personal/lock-trial.qml" call locker retireIdle "${WAYLAND_DISPLAY:-wayland}" >/dev/null 2>&1 || true
    exit 0
fi
[[ -z "${1:-}" || "${1:-}" == "--fallback" ]] || exit 2
exec 9>"$runtime/personal-lock-${WAYLAND_DISPLAY:-wayland}.guard"
flock -n 9 || exit 0
if pgrep -u "$(id -u)" -x hyprlock >/dev/null; then
    exit 0
fi
if [[ "${1:-}" == "--fallback" ]]; then
    exec hyprlock
fi
if command -v qs >/dev/null && [[ -r "$HOME/.config/quickshell/personal/lock-trial.qml" ]]; then
    qs -p "$HOME/.config/quickshell/personal/lock-trial.qml" && exit 0
fi
# A failed launch may leave the compositor locked; try the retained locker.
exec hyprlock

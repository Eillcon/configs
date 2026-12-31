#!/usr/bin/env bash
# One locker per graphical session. Never terminate a running locker.
set -u
runtime="${XDG_RUNTIME_DIR:?Missing runtime directory}"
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

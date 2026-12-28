#!/usr/bin/env bash
# Installed as a root-owned session entry; runs only as the authenticated user.
set -euo pipefail
[[ $(id -u) != 0 ]] || exit 1
theme="${1:-f40}"
[[ "$theme" =~ ^[a-z][a-z0-9-]{0,63}$ ]] || exit 2
: "${HOME:?}"
if [[ -z "${DBUS_SESSION_BUS_ADDRESS:-}" && -n "${XDG_RUNTIME_DIR:-}" && -S "$XDG_RUNTIME_DIR/bus" ]]; then
    export DBUS_SESSION_BUS_ADDRESS="unix:path=$XDG_RUNTIME_DIR/bus"
fi
state="${XDG_STATE_HOME:-$HOME/.local/state}/configs-noctalia"
umask 077
mkdir -p "$state"
exec >>"$state/greeter-session.log" 2>&1
echo "=== $(date -Iseconds) Personal Noctalia login ==="
# Same tested direct TTY launch; the password/authentication belongs to greetd/PAM.
exec /usr/bin/bash "$HOME/configs/linux/noctalia/fresh.sh" --theme "$theme"

#!/usr/bin/env bash
# Optional integration check. Requires notify-send and permission to bind a private D-Bus socket.
set -euo pipefail
cd "$(dirname "$0")"
scratch=$(mktemp -d /tmp/notifications-burst.XXXXXXXX)
trap 'rm -rf -- "$scratch"' EXIT
mkdir -m 700 "$scratch"/{runtime,home}
cp ../../chezmoi/dot_config/quickshell/{NotificationHistory,NotificationPreview}.qml "$scratch/"
cp notification-bus.qml "$scratch/shell.qml"
qs_binary=${QUICKSHELL_TEST_BINARY:-/usr/bin/quickshell}
env -i PATH=/usr/bin LANG=C.UTF-8 HOME="$scratch/home" XDG_RUNTIME_DIR="$scratch/runtime" \
    QT_QPA_PLATFORM=offscreen QS_NO_RELOAD_POPUP=1 \
    dbus-run-session -- bash -s -- "$scratch" "$qs_binary" <<'SESSION'
set -euo pipefail
cd "$1"
qs_binary=$2
"$qs_binary" --no-color -p "$PWD/shell.qml" > shell.log 2>&1 &
shell_pid=$!
cleanup() {
    local status=$?
    if (( status )); then cat shell.log >&2; fi
    kill "$shell_pid" 2>/dev/null || :
    wait "$shell_pid" 2>/dev/null || :
}
trap cleanup EXIT
ipc() { "$qs_binary" ipc -p "$PWD/shell.qml" call test "$@"; }
wait_for() {
    local attempt
    for attempt in {1..50}; do
        if "$@"; then return 0; fi
        sleep .05
    done
    return 1
}
eq() { [[ $(ipc "$1" 2>/dev/null) == "$2" ]]; }
wait_for eq count 0
for index in {1..40}; do notify-send --app-name Burst --expire-time 0 "Message $index"; done
wait_for eq count 30
wait_for eq latest 'Burst  ·  Message 40'
wait_for eq banner 'Burst  ·  Message 40'
ipc setQuiet
wait_for eq banner ''
notify-send --app-name Burst --expire-time 0 'Quiet message'
wait_for eq latest 'Burst  ·  Quiet message'
wait_for eq banner ''
printf '\n// Exercise a real hot reload.\n' >> shell.qml
reloaded() { [[ $(grep -c 'Configuration Loaded' shell.log) -ge 2 ]]; }
wait_for reloaded
wait_for eq quiet true
wait_for eq banner ''
echo 'PASS: isolated 40-notification burst, 30-entry limit, latest banner and DND across reload'
SESSION

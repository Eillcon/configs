#!/usr/bin/env bash
# Start or verify exactly this named personal Quickshell config, only in Wayland.
set -euo pipefail
: "${XDG_RUNTIME_DIR:?No runtime directory}" "${WAYLAND_DISPLAY:?No Wayland session}"
[[ -O "$XDG_RUNTIME_DIR" && -d "$XDG_RUNTIME_DIR" && ! -L "$XDG_RUNTIME_DIR" ]] || exit 1
dir="$HOME/.config/quickshell/personal"
umask 077
exec 9>"$XDG_RUNTIME_DIR/configs-quickshell.lock"
flock -w 35 9
if [[ ${1:-} == stop ]]; then
    # Path-filtered, never kill another configuration.
    timeout 8 qs kill -p "$dir" || true
    exit 0
fi
[[ ${1:-} == start ]] || { echo "Usage: session.sh start|stop" >&2; exit 2; }
expected=$(python3 - "$dir/core/Settings.qml" <<'PY'
import pathlib,re,sys
text=pathlib.Path(sys.argv[1]).read_text()
match=re.search(r'^\s*readonly property string revision: "([a-f0-9]{64})"$', text, re.M)
if not match:
    raise SystemExit("Missing shell revision")
print(match.group(1))
PY
)
status() {
    timeout 2 qs ipc -p "$dir" call desktop status 2>/dev/null
}
current_revision() {
    python3 -c 'import json,sys; print(json.load(sys.stdin)["revision"])' 2>/dev/null
}
if raw=$(status); then
    # Allow Quickshell's own file watcher to pick up new generated sources.
    for ((i=0; i<12; i++)); do
        rev=$(printf '%s' "$raw" | current_revision) || rev=""
        if [[ "$rev" == "$expected" ]]; then exit 0; fi
        sleep 0.2
        raw=$(status) || raw=""
    done
    # Only restart an instance that actually exposes our desktop IPC.
    if [[ -n "$rev" ]]; then timeout 8 qs kill -p "$dir"; else
        echo "Personal shell IPC did not return a valid revision" >&2; exit 1
    fi
fi
# -n prevents duplicates even if startup/login and deployment overlap.
timeout 12 qs -n -d -p "$dir" 9>&-
for ((i=0; i<25; i++)); do
    if raw=$(status); then
        rev=$(printf '%s' "$raw" | current_revision) || rev=""
        if [[ "$rev" == "$expected" ]]; then exit 0; fi
    fi
    sleep 0.2
done
echo 'Personal Quickshell failed readiness check; inspect: qs log -p ~/.config/quickshell/personal' >&2
exit 1

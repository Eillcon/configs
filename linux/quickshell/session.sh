#!/usr/bin/env bash
# Start or verify exactly this named personal Quickshell config, only in Wayland.
set -euo pipefail
: "${XDG_RUNTIME_DIR:?No runtime directory}" "${WAYLAND_DISPLAY:?No Wayland session}"
[[ -O "$XDG_RUNTIME_DIR" && -d "$XDG_RUNTIME_DIR" && ! -L "$XDG_RUNTIME_DIR" ]] || exit 1
dir="$HOME/.config/quickshell/personal"
umask 077
# Different config paths (including disposable tests) have independent locks.
lock_id=$(printf '%s' "$dir" | sha256sum | cut -d' ' -f1)
exec 9>"$XDG_RUNTIME_DIR/configs-quickshell-$lock_id.lock"
flock -w 35 9
status() {
    timeout 2 qs ipc -p "$dir" call desktop status 2>/dev/null
}
wait_stopped() {
    for ((i=0; i<10; i++)); do
        if ! status >/dev/null; then return 0; fi
        sleep 0.2
    done
    echo "Personal shell still responds after stop" >&2
    return 1
}
if [[ ${1:-} == stop ]]; then
    # Path-filtered; no broad process matching or killing other configurations.
    timeout 8 qs kill -p "$dir" || true
    wait_stopped
    if [[ -f "$HOME/.configs-rework-state/appearance-preview.json" ]]; then
        python3 "$HOME/configs/linux/appearance/editor.py" restore-files
    fi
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
current_revision() {
    python3 -c 'import json,re,sys; r=json.load(sys.stdin)["revision"]; assert re.fullmatch("[a-f0-9]{64}", r); print(r)' 2>/dev/null
}
if raw=$(status); then
    rev=$(printf '%s' "$raw" | current_revision) || { echo "Invalid personal shell status" >&2; exit 1; }
    if [[ "$rev" == "$expected" ]]; then exit 0; fi
    # A changed revision deliberately starts a clean shell from committed files.
    # Atomic file replacement was observed not to trigger a hot reload in the VM.
    # Keep a responding shell alive if the current package cannot safely
    # launch against Qt. The installer/us can offer a package repair.
    if ! timeout 5 qs --private-check-compat; then
        echo "Quickshell compatibility check failed; keeping the running shell. Run cpull to repair." >&2
        exit 1
    fi
    echo "Personal shell revision changed; restarting personal shell."
    timeout 8 qs kill -p "$dir"
    wait_stopped
    # Only a live revision replacement needs legacy locker migration. A new
    # graphical session cannot have a surviving previous session preloader.
    if [[ "${CONFIGS_SHELL_TEST:-}" != 1 ]]; then
        bash "$dir/lock.sh" --retire 9>&- || true
    fi
fi
# A crashed/terminated shell must not leave temporary app appearance on disk.
if [[ -f "$HOME/.configs-rework-state/appearance-preview.json" ]]; then
    python3 "$HOME/configs/linux/appearance/editor.py" restore-files
    python3 "$HOME/configs/linux/appearance/editor.py" restore-preview || echo "Runtime appearance restore failed; check settings" >&2
fi
logger -t configs-startup "Personal shell launching" || true
# -n prevents duplicates even if startup/login and deployment overlap.
# VirtualBox graphics can reject Qt Quick GPU-backed Wayland buffers.
# Use the deployed profile, not the host's environment or username.
if grep -Eq '^[[:space:]]*readonly property string profile: "vm"$' "$dir/core/Settings.qml" &&
    [[ "$(systemd-detect-virt --vm 2>/dev/null || true)" == oracle ]]; then
    QT_QUICK_BACKEND=software timeout 12 qs -n -d -p "$dir" 9>&-
else
    timeout 12 qs -n -d -p "$dir" 9>&-
fi
for ((i=0; i<25; i++)); do
    if raw=$(status); then
        rev=$(printf '%s' "$raw" | current_revision) || rev=""
        if [[ "$rev" == "$expected" ]]; then
            logger -t configs-startup "Personal shell IPC ready" || true
            exit 0
        fi
    fi
    sleep 0.2
done
echo 'Personal Quickshell failed readiness check; inspect: qs log -p ~/.config/quickshell/personal' >&2
exit 1

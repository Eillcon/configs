#!/usr/bin/env bash
# Fresh Arch-family VM, run from a regular user's local TTY.
set -euo pipefail
root="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
[[ $(id -u) != 0 ]] || { echo "Run as your regular VM user, not root."; exit 1; }
if [[ "${1:-}" == --install ]]; then
    [[ $# == 1 ]] || { echo "Use --install alone"; exit 2; }
    command -v pacman >/dev/null || { echo "Arch-family distro required"; exit 1; }
    pkgs="$(python3 - "$root/../packages.toml" <<'PY'
import sys,tomllib
with open(sys.argv[1],"rb") as f:
    p=tomllib.load(f)["arch"]["trials"]["noctalia"]
assert not p["aur"]
print("\n".join(p["native"]))
PY
)"
    mapfile -t packages <<< "$pkgs"
    sudo pacman -Syu --needed "${packages[@]}"
    exit
fi
[[ -z "${WAYLAND_DISPLAY:-}" && -z "${HYPRLAND_INSTANCE_SIGNATURE:-}" ]] || { echo "Run from a fresh TTY, not inside a compositor"; exit 1; }
: "${XDG_RUNTIME_DIR:?Log in locally as your normal user}"
[[ -O "$XDG_RUNTIME_DIR" && -d "$XDG_RUNTIME_DIR" && ! -L "$XDG_RUNTIME_DIR" ]]
for cmd in start-hyprland noctalia foot python3 magick pgrep flock; do
    command -v "$cmd" >/dev/null || { echo "Missing $cmd; run bash linux/noctalia/fresh.sh --install"; exit 1; }
done
version="$(noctalia --version)"
[[ "$version" =~ (^|[^0-9])5\.8\.0([^0-9]|$) ]] || { echo "Expected Noctalia 5.8.0; found $version. Stop and review version compatibility."; exit 1; }
exec 9>"$XDG_RUNTIME_DIR/configs-noctalia-trial.lock"
flock -n 9 || { echo "A trial is already running"; exit 1; }
for proc in Hyprland noctalia quickshell qs; do
    if pgrep -u "$(id -u)" -x "$proc" >/dev/null; then echo "$proc already running; use a clean session."; exit 1; fi
done
umask 077
tmp="$(mktemp -d "$XDG_RUNTIME_DIR/configs-noctalia-fresh.XXXXXXXX")"
cleanup() {
    if pgrep -u "$(id -u)" -x noctalia >/dev/null; then
        echo "Noctalia still running. Preserving private trial directory at $tmp for troubleshooting."
    else
        rm -rf -- "$tmp"
    fi
}
trap cleanup EXIT
export NOCTALIA_CONFIG_HOME="$tmp/config" NOCTALIA_STATE_HOME="$tmp/state" NOCTALIA_DATA_HOME="$tmp/data"
mkdir -p "$NOCTALIA_CONFIG_HOME" "$NOCTALIA_STATE_HOME" "$NOCTALIA_DATA_HOME"
python3 "$root/render.py" --fresh --output "$NOCTALIA_CONFIG_HOME/noctalia" "$@"
noctalia config validate "$NOCTALIA_CONFIG_HOME/noctalia"
echo "Starting the isolated Hyprland/Noctalia VM session. Super+Shift+E exits. Lock screen disabled; do not suspend or lock in this test."
start-hyprland -- --config "$NOCTALIA_CONFIG_HOME/noctalia/hyprland.lua"

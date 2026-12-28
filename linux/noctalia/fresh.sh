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
[[ -z "${WAYLAND_DISPLAY:-}" && -z "${DISPLAY:-}" && -z "${UMBRIEL_SOCKET:-}" && -z "${HYPRLAND_INSTANCE_SIGNATURE:-}" ]] || { echo "Run from a fresh TTY, not inside a compositor"; exit 1; }
: "${XDG_RUNTIME_DIR:?Log in locally as your normal user}"
[[ -O "$XDG_RUNTIME_DIR" && -d "$XDG_RUNTIME_DIR" && ! -L "$XDG_RUNTIME_DIR" ]]
for cmd in umbriel noctalia foot zsh yazi python3 magick pgrep flock; do
    command -v "$cmd" >/dev/null || { echo "Missing $cmd; run bash linux/noctalia/fresh.sh --install"; exit 1; }
done
version="$(noctalia --version)"
[[ "$version" =~ (^|[^0-9])5\.8\.0([^0-9]|$) ]] || { echo "Expected Noctalia 5.8.0; found $version. Stop and review version compatibility."; exit 1; }
umbriel_version="$(umbriel --version)"
[[ "$umbriel_version" =~ (^|[^0-9])1\.1\.0([^0-9]|$) ]] || { echo "Expected Umbriel 1.1.0; found $umbriel_version. Stop and review version compatibility."; exit 1; }
# The trial targets a single connected VM display. Do not guess its connector.
if [[ -n "${UMBRIEL_OUTPUT:-}" ]]; then
    connector="$UMBRIEL_OUTPUT"
else
    connectors=()
    for status in /sys/class/drm/card*-*/status; do
        [[ -f "$status" && $(<"$status") == connected ]] || continue
        name="${status%/status}"; name="${name##*/}"; connectors+=("${name#*-}")
    done
    [[ ${#connectors[@]} == 1 ]] || { echo "Expected one connected DRM output; set UMBRIEL_OUTPUT to your VM connector (see /sys/class/drm)."; exit 1; }
    connector="${connectors[0]}"
fi
exec 9>"$XDG_RUNTIME_DIR/configs-noctalia-trial.lock"
flock -n 9 || { echo "A trial is already running"; exit 1; }
for proc in Hyprland umbriel noctalia quickshell qs; do
    if pgrep -u "$(id -u)" -x "$proc" >/dev/null; then echo "$proc already running; use a clean session."; exit 1; fi
done
# Preserve the existing ephemeral recovery route; opt in via profile.sh.
if [[ "${1:-}" == --disposable ]]; then
    shift
elif [[ -f "$HOME/.local/share/configs-noctalia-profile/profile.json" ]]; then
    echo "Launching persistent profile; use profile.sh select to change its theme."
    python3 "$root/personal_profile.py" launch --connector "$connector" 9>&-
    exit
fi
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
python3 "$root/render.py" --fresh --connector "$connector" --output "$NOCTALIA_CONFIG_HOME/noctalia" "$@"
noctalia config validate "$NOCTALIA_CONFIG_HOME/noctalia"
umbriel config validate -c "$NOCTALIA_CONFIG_HOME/noctalia/umbriel.toml"
echo "Starting isolated Umbriel/Noctalia VM session. Super+Shift+E requests exit. Lock screen disabled; do not suspend or lock in this test."
# Umbriel 1.1.0's systemd start-umbriel path discards CLI arguments:
# umbriel.service executes the bare binary, not the supplied -c profile.
# Direct invocation is required to retain the private generated configuration.
umbriel -c "$NOCTALIA_CONFIG_HOME/noctalia/umbriel.toml" 9>&-

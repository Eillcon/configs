#!/usr/bin/env bash
# Opt-in graphical login for the fresh Arch VM, no production installer changes.
set -euo pipefail
root="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
[[ $(id -u) != 0 ]] || { echo "Run as the normal VM user"; exit 1; }
[[ -z "${WAYLAND_DISPLAY:-}" && -z "${DISPLAY:-}" ]] || { echo "Run from a TTY"; exit 1; }
[[ "$root" == "$HOME/configs/linux/noctalia" ]] || { echo "Trial login expects ~/configs"; exit 1; }
[[ "${1:-}" == --install && $# -le 2 ]] || { echo "Usage: greeter.sh --install [theme]"; exit 2; }
theme="${2:-f40}"
command -v pacman >/dev/null
if systemctl is-active --quiet greetd || systemctl is-active --quiet display-manager.service; then
    echo "An active display manager exists. Stop and review before replacing it."; exit 1
fi
if [[ -L /etc/systemd/system/display-manager.service && "$(basename "$(readlink -f /etc/systemd/system/display-manager.service)")" != greetd.service ]]; then
    echo "Another display manager is configured. Refusing to replace it."; exit 1
fi
for proc in umbriel noctalia; do
    if pgrep -u "$(id -u)" -x "$proc" >/dev/null; then echo "Exit the running desktop first."; exit 1; fi
done
pkgs="$(python3 - "$root/../packages.toml" <<'PY'
import sys,tomllib
with open(sys.argv[1],"rb") as f:
    p=tomllib.load(f)["arch"]["trials"]["noctalia_greeter"]
assert not p["aur"]
print("\n".join(p["native"]))
PY
)"
mapfile -t packages <<< "$pkgs"
sudo pacman -Syu --needed "${packages[@]}"
for spec in 'umbriel 1.1.0' 'noctalia 5.8.0' 'noctalia-greeter 1.7.3'; do
    read -r cmd expected <<< "$spec"
    version="$("$cmd" --version)"
    pattern="${expected//./\\.}"
    [[ "$version" =~ (^|[^0-9])$pattern([^0-9]|$) ]] || { echo "Expected $spec; found $version"; exit 1; }
done
getent passwd greeter >/dev/null
getent group greeter >/dev/null
[[ -x /usr/bin/noctalia-greeter-session ]]
tmp="$(mktemp -d)"
trap 'rm -rf -- "$tmp"' EXIT
sudo cat /etc/greetd/config.toml > "$tmp/original.toml"
python3 "$root/greeter.py" --theme "$theme" --greetd "$tmp/original.toml" --output "$tmp/generated"
# Do not overwrite other administrators' greeter settings or a conflicting session.
for path in /usr/local/bin/configs-noctalia-session /usr/local/share/wayland-sessions/configs-noctalia.desktop; do
    if sudo test -e "$path"; then echo "Existing trial session file: $path; refusing to overwrite"; exit 1; fi
done
if sudo test -e /etc/greetd/config.toml.configs-noctalia-backup; then
    echo "Backup already exists; refusing a second install."; exit 1
fi
if sudo test -e /etc/greetd/greeter.toml.configs-noctalia-backup; then
    echo "Greeter backup already exists; refusing a second install."; exit 1
fi
sudo install -o root -g root -m 0600 "$tmp/original.toml" /etc/greetd/config.toml.configs-noctalia-backup
sudo install -o root -g root -m 0644 "$tmp/generated/greetd.toml" /etc/greetd/config.toml
sudo systemd-tmpfiles --create noctalia-greeter.conf
sudo noctalia-greeter-apply-appearance --setup-system
sudo install -o root -g root -m 0600 /var/lib/noctalia-greeter/greeter.toml /etc/greetd/greeter.toml.configs-noctalia-backup
sudo install -o greeter -g greeter -m 0600 "$tmp/generated/greeter.toml" /var/lib/noctalia-greeter/greeter.toml
sudo install -o greeter -g greeter -m 0600 "$tmp/generated/wallpaper.webp" /var/lib/noctalia-greeter/personal-wallpaper.webp
sudo install -D -o root -g root -m 0755 "$root/greeter-session.sh" /usr/local/bin/configs-noctalia-session
sudo install -D -o root -g root -m 0644 "$tmp/generated/session.desktop" /usr/local/share/wayland-sessions/configs-noctalia.desktop
# Set boot target only after all setup succeeds. Do not replace a live TTY.
sudo systemctl enable greetd.service
sudo systemctl set-default graphical.target
echo "Greeter configured. Run sudo reboot, select Personal Noctalia (Umbriel), and log in."

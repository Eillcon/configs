#!/usr/bin/env bash
# Read-only audit. No sudo, removal, service changes, package downloads or app-profile reads.
set -euo pipefail
export LC_ALL=C
cd -- "$(dirname -- "$0")"
section() { printf '\n--- %s ---\n' "$*"; }
run() { "$@" || printf '[Command unavailable or returned nonzero: %s]\n' "$1"; }
command -v pacman >/dev/null || { echo 'Run this on the Arch trial machine.' >&2; exit 1; }
section "Revision and required packages"
git rev-parse --short HEAD
git status --short
mapfile -t required < packages/desktop.txt
run pacman -T "${required[@]}"
section "Installed inventory and explicit package classification"
mapfile -t installed < <(pacman -Qq)
mapfile -t explicit < <(pacman -Qqe)
printf 'Installed: %s; explicit: %s\n' "${#installed[@]}" "${#explicit[@]}"
declare -A declared=()
for p in "${required[@]}"; do declared[$p]=1; done
for p in "${explicit[@]}"; do
    if [[ ${declared[$p]+yes} ]]; then printf 'desktop-required %s\n' "$p"
    else printf 'review-other %s\n' "$p"; fi
done
section "Foreign packages and unrequired dependencies (not removal lists)"
run pacman -Qm
run pacman -Qdt
section "Installed optional and historical feature packages"
for p in grim slurp wl-clipboard libnotify tesseract tesseract-data-eng hyprpicker pacman-contrib gamemode mangohud imagemagick gpu-screen-recorder brightnessctl upower libpulse qt6ct xdg-desktop-portal-wlr fastfetch duf dust swappy joyutils kdeconnect easyeffects wdisplays tuios-bin; do
    if pacman -Q "$p" 2>/dev/null; then :; else printf '%s absent\n' "$p"; fi
done
section "Running system services"
run systemctl list-units --type=service --state=running --no-pager --no-legend
section "Enabled system services"
run systemctl list-unit-files --type=service --state=enabled --no-pager --no-legend
section "Running user services"
run systemctl --user list-units --type=service --state=running --no-pager --no-legend
section "Enabled user services and timers"
run systemctl --user list-unit-files --type=service,timer --state=enabled --no-pager --no-legend
section "Optional update timer and capture service"
for unit in configs-update-check.timer configs-screen-capture.service; do
    printf '%s: ' "$unit"; systemctl --user is-active "$unit" || :
done
section "Obsolete project paths (inspect only)"
for name in ControllerState.qml ControllerPage.qml ControllerView.qml GameSettings.qml; do
    path="$HOME/.config/quickshell/$name"
    if [[ -L $path ]]; then
        printf '%s -> %s\n' "$path" "$(readlink -- "$path")"
    elif [[ -e $path ]]; then printf 'Review copied or user-owned file: %s\n' "$path"; fi
done
path="$HOME/.local/bin/controller-stream"
if [[ -e $path || -L $path ]]; then
    printf 'Review retired helper: %s\n' "$path"
fi
section "Dangling Quickshell links (no action taken)"
if [[ -d $HOME/.config/quickshell ]]; then
    find "$HOME/.config/quickshell" -maxdepth 1 -xtype l -printf '%p -> %l\n'
fi
section "Desktop resources (RSS, not additive PSS)"
ps -e -o pid,comm,rss,%cpu --sort=-rss | head -n 26 || :
free -m
df -h /
section "Filesystem health counters (read-only; may need privileges)"
if command -v btrfs >/dev/null && [[ $(findmnt -n -o FSTYPE -T "$HOME") == btrfs ]]; then
    btrfs device stats "$HOME" || printf 'If permission denied, run sudo btrfs device stats /home separately.\n'
fi
printf '\nAudit complete. Review the output before making changes; review-other does not mean unused.\n'

#!/usr/bin/env bash
# Deploy the personal desktop on an existing CachyOS installation.
set -euo pipefail
directory="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
die() { echo "Installation error: $*" >&2; exit 1; }
(( EUID != 0 )) || die "Run as your normal user, not root."
pull=false
dry=false
packages=true
stack_state="${XDG_STATE_HOME:-$HOME/.local/state}/configs/gaming"
gaming=false
[[ ! -f "$stack_state" ]] || gaming=true
gaming_choice=""
for arg in "$@"; do
    case "$arg" in
        --pull) pull=true ;;
        --dry-run) dry=true ;;
        --apply) ;;
        --gaming) gaming=true; gaming_choice=--gaming ;;
        --no-gaming) gaming=false; gaming_choice=--no-gaming ;;
        --skip-packages) packages=false ;;
        --help|-h)
            echo "Usage: install.sh [--pull] [--dry-run|--apply] [--skip-packages] [--gaming|--no-gaming]"
            exit 0 ;;
        *) die "Unknown argument: $arg" ;;
    esac
done
source /etc/os-release
[[ ${ID:-} == cachyos && $(uname -m) == x86_64 ]] || die "An installed x86_64 CachyOS system is required."
if $pull; then
    ! $dry || die "--pull cannot be combined with --dry-run"
    git -C "$directory/.." pull --ff-only
    args=()
    $packages || args+=(--skip-packages)
    [[ -z "$gaming_choice" ]] || args+=("$gaming_choice")
    exec "$directory/install.sh" "${args[@]}"
fi
if ! command -v python3 >/dev/null; then
    if $dry; then
        die "Python 3 is required to preview the application selections; install python first."
    elif $packages; then
        sudo pacman -Syu --needed python
    else
        die "Python 3 is required for configuration deployment."
    fi
fi
args=(install --shell-only)
$packages || args+=(--skip-packages)
$dry && args+=(--dry-run)
cd "$directory/impasto"
./setup "${args[@]}"
if $gaming && $packages; then
    mapfile -t games < <(sed 's/#.*//; /^[[:space:]]*$/d' "$directory/impasto/packages/gaming-pacman.txt")
    if $dry; then
        printf "Would install gaming package: %s\n" "${games[@]}"
    else
        sudo pacman -Syu --needed "${games[@]}"
    fi
fi
if $dry; then
    echo "Would select Zsh and Brave if available."
    echo "Would enable SDDM if installed and no display manager is configured."
    exit 0
fi
if [[ $(systemctl show -p LoadState --value display-manager.service) == not-found ]]; then
    pacman -Q sddm >/dev/null 2>&1 || die "SDDM is missing; install it using CachyOS package management."
    sudo systemctl enable sddm.service
else
    echo "Existing display manager preserved."
fi
if [[ -x /usr/bin/zsh ]] && grep -Fxq /usr/bin/zsh /etc/shells; then
    if [[ $(getent passwd "$(id -un)" | cut -d: -f7) != /usr/bin/zsh ]]; then
        chsh -s /usr/bin/zsh
    fi
fi
if command -v xdg-settings >/dev/null && [[ -f /usr/share/applications/brave-browser.desktop ]]; then
    xdg-settings set default-web-browser brave-browser.desktop || echo "Set Brave as default from desktop settings."
fi
if [[ -n "$gaming_choice" ]]; then
    if $gaming; then
        mkdir -p "$(dirname "$stack_state")"
        touch "$stack_state"
    else
        rm -f "$stack_state"
    fi
fi
echo "Desktop deployment complete. Reboot or log out to start the Hyprland session."

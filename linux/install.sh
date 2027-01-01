#!/usr/bin/env bash
# Standalone reconciliation entry point for an existing bootable Arch system.
set -euo pipefail
directory="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
if (( EUID == 0 )); then
    echo "Run as your normal user, not root." >&2
    exit 1
fi
# Pull only when requested; never reset/stash local changes. Read-only modes
# and help cannot update the checkout.
pull=false
readonly_mode=false
forward=()
for arg in "$@"; do
    case "$arg" in
        --pull) pull=true ;;
        --dry-run|--verify|--help|-h) readonly_mode=true; forward+=("$arg") ;;
        *) forward+=("$arg") ;;
    esac
done
if $pull; then
    ! $readonly_mode || { echo "--pull requires apply" >&2; exit 2; }
    git -C "$directory/.." pull --ff-only
fi
set -- "${forward[@]}"
if ! command -v python3 >/dev/null; then
    mode=apply
    mode_seen=false
    accept=false
    boot=false
    args=("$@")
    for ((i=0; i<${#args[@]}; i++)); do
        case "${args[i]}" in
            --apply|--dry-run|--verify)
                ! $mode_seen || { echo "Choose exactly one mode" >&2; exit 2; }
                mode_seen=true; mode="${args[i]#--}" ;;
            --profile)
                (( i+1 < ${#args[@]} )) || { echo "Missing profile" >&2; exit 2; }
                i=$((i+1))
                [[ ${args[i]} == vm || ${args[i]} == laptop || ${args[i]} == desktop ]] ||
                    { echo "Unknown profile" >&2; exit 2; } ;;
            --accept-candidate) accept=true ;;
            --confirm-boot) boot=true ;;
            --enable-cachyos|--enable-multilib|--replace-existing) ;;
            --help|-h) echo "Usage: install.sh [--pull] [--profile vm|laptop|desktop] [--dry-run|--apply|--verify] [--accept-candidate --confirm-boot] [--enable-cachyos] [--enable-multilib] [--replace-existing]"; exit 0 ;;
            *) echo "Unknown argument: ${args[i]}" >&2; exit 2 ;;
        esac
    done
    [[ $mode == apply ]] || { echo "Python missing; read-only modes cannot bootstrap packages." >&2; exit 1; }
    source /etc/os-release
    [[ ${ID:-} == arch && $(uname -m) == x86_64 ]] || { echo "Plain x86_64 Arch required" >&2; exit 1; }
    command -v sudo >/dev/null || { echo "Configure sudo for this user first" >&2; exit 1; }
    for mount in /boot /efi /boot/efi; do
        if findmnt --fstab --mountpoint "$mount" --noheadings >/dev/null; then
            findmnt --mountpoint "$mount" --noheadings >/dev/null || { echo "Boot mount missing: $mount" >&2; exit 1; }
        fi
    done
    if ! $accept || ! $boot; then
        [[ -t 0 ]] || { echo "Python bootstrap requires interactive approval or --accept-candidate --confirm-boot" >&2; exit 1; }
        read -r -p "Python missing. Confirm recovery backup and authorize full system upgrade to install Python? [y/N] " answer
        [[ $answer == [yY] || $answer == [yY][eE][sS] ]] || exit 1
    fi
    sudo pacman -Syu --needed python
fi
exec python3 "$directory/tools/install.py" "$@"

#!/usr/bin/env bash
# First-stage bootstrap from a bootable Arch installation. Never install on dry-run.
# The Python installer provisions the separate Limine entry on the supported VM layout;
# it never switches firmware default or removes systemd-boot.
set -euo pipefail
directory="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
if (( EUID == 0 )); then
    echo "Run as your normal user, not root." >&2
    exit 1
fi
if ! command -v python3 >/dev/null; then
    apply=false
    accept=false
    boot=false
    profile=""
    mode=""
    args=("$@")
    for ((i=0; i<${#args[@]}; i++)); do
        arg="${args[i]}"
        case "$arg" in
            --apply|--dry-run|--verify)
                [[ -z $mode ]] || { echo "Choose exactly one mode" >&2; exit 2; }
                mode=$arg
                [[ $arg != --apply ]] || apply=true ;;
            --profile)
                (( i+1 < ${#args[@]} )) || { echo "Missing profile" >&2; exit 2; }
                i=$((i+1)); profile="${args[i]}" ;;
            --accept-candidate) accept=true ;;
            --confirm-boot) boot=true ;;
            --enable-cachyos|--enable-multilib) ;;
            --help|-h) echo "Usage: install.sh --profile vm|laptop|desktop [--dry-run|--apply|--verify] [--accept-candidate --confirm-boot] [--enable-cachyos] [--enable-multilib]"; exit 0 ;;
            *) echo "Unknown argument: $arg" >&2; exit 2 ;;
        esac
    done
    [[ $profile == vm || $profile == desktop || $profile == laptop ]] || { echo "Choose --profile vm, desktop or laptop" >&2; exit 2; }
    if ! $apply || ! $accept || ! $boot; then
        echo "Python is missing. Read-only plan requires Python; explicit apply bootstraps Python after accepted boot review." >&2
        exit 1
    fi
    # The Python installer repeats the OS and boot checks before its transaction.
    # shellcheck disable=SC1091
    source /etc/os-release
    [[ ${ID:-} == arch && $(uname -m) == x86_64 ]] || { echo "Plain x86_64 Arch required" >&2; exit 1; }
    command -v sudo >/dev/null || { echo "Configure sudo for this user first" >&2; exit 1; }
    for mount in /boot /efi /boot/efi; do
        if findmnt --fstab --mountpoint "$mount" --noheadings >/dev/null; then
            findmnt --mountpoint "$mount" --noheadings >/dev/null || { echo "Boot mount missing: $mount" >&2; exit 1; }
        fi
    done
    # A full system upgrade is intentional; never refresh databases in isolation.
    sudo pacman -Syu --needed python
fi
exec python3 "$directory/tools/install.py" "$@"

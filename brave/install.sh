#!/usr/bin/env bash
set -euo pipefail
if (( EUID == 0 )); then
    echo 'Run as your regular user.' >&2
    exit 1
fi
if pacman -Q brave-bin >/dev/null 2>&1; then
    echo 'brave-bin is already installed.'
    exit 0
fi
work=$(mktemp -d)
trap 'rm -rf -- "$work"' EXIT
git clone https://aur.archlinux.org/brave-bin.git "$work/brave-bin"
cd "$work/brave-bin"
printf 'Review package sources in %s\n' "$PWD"
git ls-files
cat PKGBUILD
read -r -p 'Type install after reviewing the package sources: ' answer
[[ $answer == install ]] || { echo 'Cancelled.'; exit 1; }
sudo pacman -Syu --needed base-devel
makepkg -si

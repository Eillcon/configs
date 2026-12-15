#!/usr/bin/env bash
# User configuration only. Run before starting a new desktop session.
set -euo pipefail
cd "$(dirname "$0")"
if [[ ${XDG_CONFIG_HOME:-$HOME/.config} != "$HOME/.config" ]]; then
    echo 'Mango and Foot includes currently require ~/.config' >&2
    exit 1
fi
mapfile -t required < packages/desktop.txt
pacman -T "${required[@]}"
./check.sh
cm=(chezmoi --source "$PWD/chezmoi" --destination "$HOME")
theme="$HOME/.local/bin/theme"
state="${XDG_STATE_HOME:-$HOME/.local/state}/linux-desktop"
if [[ -f $state/installed ]]; then
    selection=reload
else
    # First install must not take over existing user files.
    for file in "$theme" "$HOME/.zshrc" "$HOME"/.config/{starship.toml,hypr/hyprlock.conf,foot,mango,quickshell,themes,zsh}; do
        if [[ -e $file || -L $file ]]; then
            echo "Existing $file. Review and merge manually before first installation." >&2
            exit 1
        fi
    done
    selection=apply
fi
"${cm[@]}" apply
make -B -C theme-engine install PREFIX="$HOME/.local"
if [[ $selection == reload ]]; then
    "$theme" reload
else
    "$theme" apply pantheon
    mkdir -p "$state"
    touch "$state/installed"
fi

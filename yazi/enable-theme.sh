#!/usr/bin/env bash
set -euo pipefail
(( EUID != 0 )) || { echo "Run as your regular user." >&2; exit 1; }
config=${XDG_CONFIG_HOME:-$HOME/.config}
[[ $config == "$HOME/.config" && ! -L $config && ! -L $config/yazi ]] || { echo "Unsupported or linked config directory." >&2; exit 1; }
[[ ${YAZI_CONFIG_HOME:-$config/yazi} == "$config/yazi" ]] || { echo "Custom YAZI_CONFIG_HOME: configure integration manually." >&2; exit 1; }
theme="$HOME/.local/bin/theme"
[[ -x $theme && -f $config/themes/templates/yazi.toml ]] || { echo "Deploy the updated Linux theme engine and template first." >&2; exit 1; }
mkdir -p -- "$config/yazi"
file="$config/yazi/theme.toml"
marker="$config/yazi/.configs-theme"
[[ ! -L $file && ! -L $marker && ( ! -e $file || -f $file ) && ( ! -e $marker || -f $marker ) ]] || { echo "Unsafe Yazi theme destination." >&2; exit 1; }
if [[ ! -s $marker ]]; then
    if [[ -e $file ]]; then
        read -r -p "Type theme to back up your existing Yazi theme and enable desktop theming: " answer
        [[ $answer == theme ]] || { echo "Cancelled."; exit 1; }
        backup=$(mktemp "$HOME/.yazi-theme-backup.XXXXXXXX")
        cp -- "$file" "$backup"
        printf "Backup: %s\n" "$backup"
    fi
    printf "enabled\n" > "$marker"
    if ! THEME_OFFLINE=1 "$theme" reload || ! cmp -s "$file" <("$theme" render "$("$theme" current)" "$config/themes/templates/yazi.toml"); then
        rm -f -- "$marker"
        echo "Theme generation failed or the installed engine is outdated." >&2
        exit 1
    fi
else
    THEME_OFFLINE=1 "$theme" reload
    cmp -s "$file" <("$theme" render "$("$theme" current)" "$config/themes/templates/yazi.toml") || { echo "Update the installed theme engine." >&2; exit 1; }
fi
echo "Desktop palette enabled. Reopen Yazi once to load the updated ANSI-based theme."

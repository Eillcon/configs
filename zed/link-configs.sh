#!/usr/bin/env bash
set -euo pipefail
root=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd -P)
config=${XDG_CONFIG_HOME:-$HOME/.config}
[[ $config == /* && $config != / ]] || { echo "Use an absolute XDG_CONFIG_HOME." >&2; exit 1; }
(( EUID != 0 )) || { echo "Run as your regular user." >&2; exit 1; }
shopt -s nullglob
files=()
for src in "$root/config/settings.json" "$root/config/keymap.json" "$root"/config/themes/*.json; do
    [[ -f $src && ! -L $src ]] || continue
    files+=("$src")
done
(( ${#files[@]} )) || { echo "No reviewed Zed config files in the checkout yet."; exit 0; }
for src in "${files[@]}"; do
    target="$config/zed/${src#"$root/config/"}"
    [[ ! -L $config && ! -L $config/zed && ! -L ${target%/*} ]] || { echo "Unsafe destination: $target" >&2; exit 1; }
    if [[ -L $target ]]; then
        [[ $(readlink "$target") == "$src" ]] || { echo "Unexpected symlink: $target" >&2; exit 1; }
    elif [[ -e $target ]]; then
        [[ -f $target ]] && cmp -s -- "$src" "$target" || { echo "Preserve and merge existing $target before linking." >&2; exit 1; }
    fi
done
for src in "${files[@]}"; do
    target="$config/zed/${src#"$root/config/"}"
    [[ ! -L $target ]] || continue
    mkdir -p -- "${target%/*}"
    stage=$(mktemp -d "${target%/*}/.configs-link.XXXXXXXX")
    if ! ln -s -- "$src" "$stage/link" || ! mv -T -- "$stage/link" "$target"; then rm -rf -- "$stage"; exit 1; fi
    rmdir -- "$stage"
done

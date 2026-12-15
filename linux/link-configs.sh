#!/usr/bin/env bash
# Safe, explicit links for static desktop files. Sourceable by bootstrap.
link_root=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd -P)
link_source() {
    local rel=${1#"$HOME"/}
    case "$rel" in
        .zshrc) printf "%s\n" "$link_root/chezmoi/dot_zshrc" ;;
        .config/zsh/*.zsh|.config/mango/config.conf|.config/mango/rescue.conf|.config/foot/foot.ini|.config/quickshell/*.qml|.config/quickshell/*.js|.config/quickshell/desktop.json|.config/gtk-3.0/settings.ini|.config/gtk-4.0/settings.ini)
            printf "%s\n" "$link_root/chezmoi/dot_config/${rel#.config/}" ;;
        *) return 1 ;;
    esac
}
link_configs() {
    local target src parent backup="" stage answer
    local -a pending=() conflicts=()
    [[ $HOME == /* && $HOME != / && $HOME == "$(realpath -es "$HOME")" && -d $HOME && ! -L $HOME ]] || { echo "Unsafe HOME" >&2; return 1; }
    for target in "$@"; do
        [[ $target == "$HOME/"* && $target == "$(realpath -ms "$target")" ]] || { echo "Unsafe target: $target" >&2; return 1; }
        src=$(link_source "$target") || continue
        [[ -f $src && ! -L $src ]] || { echo "Invalid source: $src" >&2; return 1; }
        parent=${target%/*}
        while [[ $parent != "$HOME" ]]; do
            [[ ! -L $parent && ( ! -e $parent || -d $parent ) ]] || { echo "Unsafe parent: $parent" >&2; return 1; }
            parent=${parent%/*}
        done
        if [[ -L $target ]]; then
            [[ $(readlink "$target") == "$src" ]] || { echo "Unexpected symlink: $target" >&2; return 1; }
            continue
        elif [[ -e $target ]]; then
            [[ -f $target ]] || { echo "Not a regular file: $target" >&2; return 1; }
            if ! cmp -s -- "$src" "$target"; then conflicts+=("$target"); fi
        fi
        pending+=("$target")
    done
    if (( ${#conflicts[@]} )); then
        printf "Existing files differ from the checkout:\n"; printf "  %s\n" "${conflicts[@]}"
        read -r -p "Type link to back up and replace these files: " answer || return 1
        [[ $answer == link ]] || { echo "Cancelled; nothing linked." >&2; return 1; }
        backup=$(mktemp -d "$HOME/.configs-link-backup.XXXXXXXX") || return 1
        for target in "${conflicts[@]}"; do
            (cd "$HOME" && cp -a --parents -- "${target#"$HOME"/}" "$backup") || return 1
        done
        printf "Backup: %s\n" "$backup"
    fi
    for target in "${pending[@]}"; do
        src=$(link_source "$target") || return 1
        mkdir -p -- "${target%/*}" || return 1
        stage=$(mktemp -d "${target%/*}/.configs-link.XXXXXXXX") || return 1
        if ! ln -s -- "$src" "$stage/link" || ! mv -T -- "$stage/link" "$target"; then
            rm -rf -- "$stage"; return 1
        fi
        rmdir -- "$stage" || return 1
        printf "Linked %s\n" "$target"
    done
}
if [[ ${BASH_SOURCE[0]} == "$0" ]]; then
    set -euo pipefail
    (( EUID != 0 )) || { echo "Run as your regular user." >&2; exit 1; }
    [[ $# == 0 ]] || { echo "Usage: ./link-configs.sh" >&2; exit 2; }
    paths=$(chezmoi --mode file --source "$link_root/chezmoi" --destination "$HOME" managed --include files,symlinks)
    targets=()
    while IFS= read -r path; do [[ -z $path ]] || targets+=("$HOME/$path"); done <<< "$paths"
    link_configs "${targets[@]}"
fi

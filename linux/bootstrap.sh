#!/usr/bin/env bash
# User configuration only. Run before starting a new desktop session.
set -euo pipefail
cd "$(dirname "$0")"
fail() { echo "$*" >&2; exit 1; }
[[ $HOME == /* && $HOME != / && $HOME == "$(realpath -es "$HOME")" ]] || fail "Use an absolute, normalized HOME"
export THEME_OFFLINE=1
[[ ${XDG_CONFIG_HOME:-$HOME/.config} == "$HOME/.config" ]] ||
    fail 'Mango and Foot includes currently require ~/.config'
[[ $# == 0 || ( $1 == restore && $# -le 2 ) ]] ||
    fail 'Usage: bootstrap.sh [restore [HOME-relative managed path]]'

cm=(chezmoi --source "$PWD/chezmoi" --destination "$HOME" --no-pager)
state="${XDG_STATE_HOME:-$HOME/.local/state}/linux-desktop"
[[ ! -L $state && ! -L $state/installed && ! -L $state/installing ]] ||
    fail 'Unexpected symlink in bootstrap state'
paths=$("${cm[@]}" managed --include files,symlinks)
[[ -n $paths ]] || fail "No managed files"
targets=()
scope=${2:-}
scope=${scope%/}
while IFS= read -r path; do
    if [[ $# -lt 2 || $path == "$scope" || $path == "$scope/"* ]]; then
        targets+=("$HOME/$path")
    fi
done <<< "$paths"
(( ${#targets[@]} )) || fail 'No matching managed files'

# Refuse redirected parent directories, special files and unexpected symlinks.
preflight() {
    local file parent
    for file in "$@"; do
        parent=${file%/*}
        while [[ $parent != "$HOME" ]]; do
            [[ ! -L $parent && ( ! -e $parent || -d $parent ) ]] ||
                fail "Unsafe directory: $parent"
            parent=${parent%/*}
        done
        if [[ -L $file ]]; then
            [[ $file == "$HOME/.local/bin/qs" && $(readlink "$file") == quickshell ]] ||
                fail "Unexpected symlink: $file"
        elif [[ -e $file && ! -f $file ]]; then
            fail "Unexpected file type: $file"
        fi
    done
}
preflight "${targets[@]}"

if [[ ${1:-} == restore ]]; then
    # Restore static files only. Never reset the checkout or copy generated state.
    "${cm[@]}" diff "${targets[@]}"
    read -r -p 'Type restore to back up and apply these targets: ' answer
    [[ $answer == restore ]] || fail 'Cancelled'
    preflight "${targets[@]}"
    mkdir -p "$state"
    backup=$(mktemp -d "$state/restore.XXXXXXXX")
    echo "Backup: $backup"
    for file in "${targets[@]}"; do
        if [[ -e $file || -L $file ]]; then
            (cd "$HOME" && cp -a --parents -- "${file#"$HOME"/}" "$backup")
        fi
    done
    "${cm[@]}" --force apply --parent-dirs "${targets[@]}"
    "${cm[@]}" verify "${targets[@]}"
    exit
fi

theme="$HOME/.local/bin/theme"
outputs=("$theme" "$HOME"/.config/{starship.toml,hypr/hyprlock.conf,foot/theme.ini,mango/theme.conf,themes/{active.json,current}})
preflight "${outputs[@]}"
mapfile -t required < packages/desktop.txt
pacman -T "${required[@]}"
if [[ ! -f $state/installed && ! -f $state/installing ]]; then
    for file in "${targets[@]}" "${outputs[@]}"; do
        [[ ! -e $file && ! -L $file ]] || fail "Existing $file. Review and merge manually."
    done
fi
./check.sh
stage=$(mktemp -d)
trap 'rm -rf -- "$stage"' EXIT
make -B -C theme-engine install PREFIX="$stage/.local"
if [[ ! -f $state/installed ]]; then
    if [[ -f $state/installing ]]; then
        # Only resume over exact first-install results. Preserve later edits.
        HOME="$stage" XDG_CONFIG_HOME="$stage/.config" XDG_STATE_HOME="$stage/.local/state" \
            "${cm[@]}" --destination "$stage" apply
        HOME="$stage" XDG_CONFIG_HOME="$stage/.config" THEME_OFFLINE=1 \
            "$stage/.local/bin/theme" apply pantheon
        for file in "${targets[@]}" "${outputs[@]}"; do
            if [[ -e $file || -L $file ]]; then
                diff -q --no-dereference "$file" "$stage/${file#"$HOME"/}" ||
                    fail "Modified during interrupted install: $file"
            fi
        done
    fi
    mkdir -p "$state"
    touch "$state/installing"
    "${cm[@]}" --force apply
else
    "${cm[@]}" --error-on-conflict apply
fi
new=$(mktemp "$theme.XXXXXXXX")
install -m755 "$stage/.local/bin/theme" "$new"
mv -T "$new" "$theme"
if [[ -f $state/installed ]]; then
    "$theme" reload
else
    "$theme" apply pantheon
    mv "$state/installing" "$state/installed"
fi

#!/usr/bin/env bash
# User configuration only. Run before starting a new desktop session.
set -euo pipefail
cd "$(dirname "$0")"
source ./link-configs.sh
fail() { echo "$*" >&2; exit 1; }
[[ $HOME == /* && $HOME != / && $HOME == "$(realpath -es "$HOME")" ]] || fail "Use an absolute, normalized HOME"
export THEME_OFFLINE=1
[[ ${XDG_CONFIG_HOME:-$HOME/.config} == "$HOME/.config" ]] ||
    fail 'Mango and Foot includes currently require ~/.config'
[[ $# == 0 || ( $1 == restore && $# -le 2 ) ]] ||
    fail 'Usage: bootstrap.sh [restore [HOME-relative managed path]]'

cm=(chezmoi --mode file --source "$PWD/chezmoi" --destination "$HOME" --no-pager)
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
            if [[ $file == "$HOME/.local/bin/qs" && $(readlink "$file") == quickshell ]]; then
                :
            elif src=$(link_source "$file") && [[ $(readlink "$file") == "$src" && -f $src && ! -L $src ]]; then
                :
            else
                fail "Unexpected symlink: $file"
            fi
        elif [[ -e $file && ! -f $file ]]; then
            fail "Unexpected file type: $file"
        fi
    done
}
preflight "${targets[@]}"
copy_targets=()
for file in "${targets[@]}"; do
    if [[ -L $file ]] && link_source "$file" >/dev/null; then
        continue
    fi
    copy_targets+=("$file")
done

if [[ ${1:-} == restore ]]; then
    # Restore static files only. Never reset the checkout or copy generated state.
    if (( ${#copy_targets[@]} )); then "${cm[@]}" diff "${copy_targets[@]}"; fi
    echo "Already-linked files follow the checkout and will not be overwritten."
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
    if (( ${#copy_targets[@]} )); then
        "${cm[@]}" --force apply --parent-dirs "${copy_targets[@]}"
        "${cm[@]}" verify "${copy_targets[@]}"
    fi
    if [[ ${CONFIGS_COPY_MODE:-0} != 1 ]]; then link_configs "${targets[@]}"; fi
    exit
fi

theme="$HOME/.local/bin/theme"
outputs=("$theme" "$HOME"/.config/{starship.toml,hypr/hyprlock.conf,foot/theme.ini,mango/theme.conf,themes/{active.json,current,gtk3.css,gtk4.css,qt6ct.conf,.brave-theme/manifest.json}})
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
    if (( ${#copy_targets[@]} )); then
        "${cm[@]}" --error-on-conflict apply --parent-dirs "${copy_targets[@]}"
    fi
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

# Link static files only after a successful copy deployment and theme generation.
if [[ ${CONFIGS_COPY_MODE:-0} != 1 ]]; then link_configs "${targets[@]}"; fi

#!/usr/bin/env bash
# Shared, non-evaluating manifest reader. Chezmoi parses TOML natively.
ROOT=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd -P)
CFG=$HOME/.config
STATE=${XDG_STATE_HOME:-$HOME/.local/state}/personal-desktop
BIN=$HOME/.local/bin
die() { printf 'configs: %s\n' "$*" >&2; exit 1; }
name_ok() { [[ $1 =~ ^[a-zA-Z0-9][a-zA-Z0-9_-]*$ ]]; }
require_chezmoi() { command -v chezmoi >/dev/null || die 'Install chezmoi first: sudo pacman -Syu --needed chezmoi'; }
workspace() {
    WORK=$(mktemp -d)
    trap 'rm -rf -- "$WORK"' EXIT
}
toml() {
    local file=$1 template=$2
    [[ -f $file && ! -L $file ]] || die "Missing manifest: $file"
    local data
    data=$(cat -- "$file")
    CONFIGS_MANIFEST=$data chezmoi --config "$ROOT/tools/chezmoi.toml" \
        --source "$WORK" --persistent-state "$WORK/parse.boltdb" --no-pager \
        execute-template '{{ $m := fromToml (env "CONFIGS_MANIFEST") }}'"$template"
}
load_selection() {
    local rows role name
    declare -gA ROLES=() SEEN=()
    declare -ga MODULES=()
    rows=$(toml "$ROOT/defaults.toml" '{{ range $key, $val := $m.roles }}{{ printf "%s|%s\n" $key $val }}{{ end }}{{ range $m.selection.additional }}{{ printf "additional|%s\n" . }}{{ end }}')
    while IFS='|' read -r role name; do
        [[ -n $role ]] || continue
        name_ok "$role" || die "Invalid role: $role"
        if [[ $role != additional ]]; then ROLES[$role]=$name; fi
        [[ -n $name ]] || continue
        name_ok "$name" || die "Invalid module: $name"
        [[ -d $ROOT/apps/$name && ! -L $ROOT/apps/$name ]] || die "Missing module: $name"
        if [[ ! ${SEEN[$name]+yes} ]]; then MODULES+=("$name"); SEEN[$name]=1; fi
    done <<< "$rows"
    for role in terminal editor browser file_manager; do
        [[ -n ${ROLES[$role]:-} ]] || die "Missing required role: $role"
    done
}
plugin_rows() {
    toml "$ROOT/linux/plugins/selected.toml" '{{ range $key, $v := $m.source }}{{ printf "%s|%s|%s|%s|%s|%s\n" $key $v.revision $v.url (join " " $v.directories) (join " " $v.ids) (join " " $v.packages) }}{{ end }}'
}
load_packages() {
    local rows name kind package key rev url dirs ids extras
    declare -gA NATIVE=() AUR=()
    rows=$(toml "$ROOT/linux/system.toml" '{{ range $m.packages.arch.required }}{{ printf "%s\n" . }}{{ end }}')
    while IFS= read -r package; do
        [[ -n $package ]] || continue
        name_ok "$package" || die "Invalid package: $package"
        NATIVE[$package]=1
    done <<< "$rows"
    for name in "${MODULES[@]}"; do
        rows=$(toml "$ROOT/apps/$name/module.toml" '{{ printf "command|%s\n" $m.application.command }}{{ range $m.packages.arch.native }}{{ printf "native|%s\n" . }}{{ end }}{{ range $m.packages.arch.aur }}{{ printf "aur|%s\n" . }}{{ end }}')
        while IFS='|' read -r kind package; do
            [[ -n $kind ]] || continue
            [[ $package =~ ^[a-zA-Z0-9][a-zA-Z0-9_.+-]*$ ]] || die "Invalid command or package in $name: $package"
            case $kind in
                command) ;;
                native) NATIVE[$package]=1 ;;
                aur) AUR[$package]=1 ;;
                *) die "Unknown manifest field: $kind" ;;
            esac
        done <<< "$rows"
    done
    rows=$(plugin_rows)
    while IFS='|' read -r key rev url dirs ids extras; do
        [[ -n $key ]] || continue
        for package in $extras; do
            name_ok "$package" || die "Invalid plugin package: $package"
            NATIVE[$package]=1
        done
    done <<< "$rows"
    if (( ${#AUR[@]} )); then NATIVE[base-devel]=1; NATIVE[git]=1; fi
}
safe_relative() {
    [[ -n $1 && $1 != /* && $1 != */ && $1 != *//* && /$1/ != */../* && /$1/ != */./* && $1 != *$'\n'* && $1 != *$'\t'* ]]
}
safe_target() {
    local p=$1 parent
    [[ $p == "$HOME/"* && $HOME != / && $HOME == "$(realpath -es "$HOME")" && -d $HOME && ! -L $HOME ]] || die "Unsafe home/target: $p"
    safe_relative "${p#"$HOME/"}" || die "Unsafe target: $p"
    [[ ! -L $p && ( ! -e $p || -f $p ) ]] || die "Unexpected target type: $p"
    parent=${p%/*}
    while [[ $parent != "$HOME" ]]; do
        [[ ! -L $parent && ( ! -e $parent || -d $parent ) ]] || die "Unsafe directory: $parent"
        parent=${parent%/*}
    done
}

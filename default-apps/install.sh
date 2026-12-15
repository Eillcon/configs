#!/usr/bin/env bash
set -euo pipefail
root=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd -P)
(( EUID != 0 )) || { echo "Run as your regular user." >&2; exit 1; }
[[ $# == 0 || ( $# == 1 && $1 == --list ) ]] || { echo "Usage: ./default-apps/install.sh [--list]" >&2; exit 2; }
apps=()
while IFS= read -r name || [[ -n $name ]]; do
    [[ -z $name || $name == \#* ]] && continue
    [[ $name =~ ^[a-zA-Z0-9][a-zA-Z0-9_-]*$ && $name != default-apps && $name != linux && -x $root/$name/install.sh && ! -L $root/$name && ! -L $root/$name/install.sh ]] || { echo "Invalid or missing app module: $name" >&2; exit 1; }
    apps+=("$name")
done < "$root/default-apps/apps.txt"
if [[ ${1:-} == --list ]]; then printf "%s\n" "${apps[@]}"; exit 0; fi
for name in "${apps[@]}"; do
    printf "\nInstalling %s\n" "$name"
    "$root/$name/install.sh"
done

#!/usr/bin/env bash
set -euo pipefail
root="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
[[ $(id -u) != 0 ]] || exit 1
if [[ "${1:-}" == --install ]]; then
    shift
    pkgs="$(python3 - "$root/../packages.toml" <<'PY'
import sys,tomllib
with open(sys.argv[1],"rb") as f:
    p=tomllib.load(f)["arch"]["trials"]["noctalia_profile"]
assert not p["aur"]
print("\n".join(p["native"]))
PY
)"
    mapfile -t packages <<< "$pkgs"
    sudo pacman -Syu --needed "${packages[@]}"
    exec python3 "$root/personal_profile.py" enable "$@"
fi
exec python3 "$root/personal_profile.py" "$@"

#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/../.."
tmp=$(mktemp -d)
trap 'rm -rf -- "$tmp"' EXIT
export HOME="$tmp/home"
mkdir -p "$HOME/Documents" "$tmp/backup" "$tmp/restore"
printf 'preserve me\n' > "$HOME/Documents/a file"
ln -s /etc/passwd "$HOME/Documents/symlink"
./backup-personal.sh create "$tmp/backup" Documents
backup=("$tmp/backup"/personal-*)
[[ ${#backup[@]} == 1 && -d ${backup[0]} ]]
./backup-personal.sh verify "${backup[0]}"
tar -xf "${backup[0]}/archive.tar" -C "$tmp/restore"
cmp "$HOME/Documents/a file" "$tmp/restore/Documents/a file"
[[ -L "$tmp/restore/Documents/symlink" ]]
if ./backup-personal.sh create "$HOME" Documents; then exit 1; fi
if ./backup-personal.sh create "$tmp/backup" ../outside; then exit 1; fi
if ./backup-personal.sh create "$tmp/backup" missing; then exit 1; fi
printf 'corrupt' >> "${backup[0]}/archive.tar"
if ./backup-personal.sh verify "${backup[0]}"; then exit 1; fi
echo 'Personal backup archive, restore drill, path guards and integrity check passed'

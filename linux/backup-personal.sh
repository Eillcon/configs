#!/usr/bin/env bash
# Explicit, unencrypted personal-file archive. No automatic selection or restore.
set -euo pipefail
umask 077
fail() { printf '%s\n' "$*" >&2; exit 1; }
usage() { fail 'Usage: backup-personal.sh create EXISTING_DIRECTORY HOME_RELATIVE_PATH... | verify BACKUP_DIRECTORY'; }
[[ $# -ge 2 ]] || usage
action=$1; destination=$2; shift 2
[[ -d $destination && ! -L $destination ]] || fail 'Select an existing real directory'
destination=$(realpath -e -- "$destination")
home=$(realpath -e -- "$HOME")
case "$action" in
create)
    (( $# > 0 )) || usage
    [[ $destination != "$home" && $destination != "$home/"* ]] || fail 'Backup destination must be outside HOME'
    for item in "$@"; do
        [[ -n $item && $item != /* && $item != . && $item != .. ]] || fail "Choose a HOME-relative path: $item"
        # Reject traversal and ambiguous path components. Tar does not dereference symlinks.
        [[ /$item/ != */../* && /$item/ != */./* ]] || fail "Invalid relative path: $item"
        [[ -e "$home/$item" || -L "$home/$item" ]] || fail "Missing path: $item"
        parent=$(realpath -e -- "$home/$(dirname -- "$item")")
        [[ $parent == "$home" || $parent == "$home/"* ]] || fail "Path parent outside HOME: $item"
    done
    if [[ $(stat -c %d -- "$home") == "$(stat -c %d -- "$destination")" ]]; then
        printf '%s\n' 'Warning: destination is on the same filesystem; this is not an independent backup.' >&2
    fi
    stage=$(mktemp -d -- "$destination/.personal-incomplete.XXXXXXXX")
    trap 'rm -rf -- "$stage"' EXIT
    tar --acls --xattrs -cf "$stage/archive.tar" -C "$home" -- "$@"
    (cd "$stage"; sha256sum -- archive.tar > SHA256SUMS; tar -tf archive.tar >/dev/null)
    suffix=${stage##*.}
    final="$destination/personal-$suffix"
    [[ ! -e $final && ! -L $final ]] || fail 'Backup directory collision'
    mv -T --no-clobber -- "$stage" "$final"
    [[ ! -e $stage ]] || fail 'Backup directory collision'
    trap - EXIT
    printf 'Created: %s\n' "$final"
    ;;
verify)
    (( $# == 0 )) || usage
    [[ -f $destination/archive.tar && ! -L $destination/archive.tar && -f $destination/SHA256SUMS && ! -L $destination/SHA256SUMS ]] || fail 'Missing archive or checksum'
    expected=$(cat -- "$destination/SHA256SUMS")
    [[ $expected =~ ^[0-9a-f]{64}"  archive.tar"$ ]] || fail 'Invalid checksum manifest'
    actual=$(cd "$destination"; sha256sum -- archive.tar)
    [[ $expected == "$actual" ]] || fail 'Checksum mismatch'
    tar -tf "$destination/archive.tar" >/dev/null
    printf 'Verified archive checksum and readability: %s\n' "$destination"
    ;;
*) usage ;;
esac

#!/usr/bin/env bash
# Restore only clean, already tracked Linux files from a reviewed commit.
# Does not change HEAD, index, remote branches, packages, services or other modules.
set -euo pipefail
fail() { printf '%s\n' "$*" >&2; exit 1; }
[[ $# == 2 || $# == 3 ]] || fail 'Usage: config-recovery.sh preview|restore REVISION [LINUX_RELATIVE_PATH]'
action=$1; revision=$2; scope=${3:-.}
[[ $action == preview || $action == restore ]] || fail 'Choose preview or restore'
cd -- "$(dirname -- "${BASH_SOURCE[0]}")"
root=$(git rev-parse --show-toplevel)
[[ $(pwd -P) == "$root/linux" ]] || fail 'Run from the Linux configuration checkout'
if [[ $scope == . ]]; then
    pathspec=':(literal)linux'
else
    [[ -n $scope && $scope != /* && /$scope/ != */../* && /$scope/ != */./* ]] || fail 'Choose a path relative to linux/'
    pathspec=":(literal)linux/$scope"
fi
old=$(git -C "$root" rev-parse --verify --end-of-options "$revision^{commit}")
current=$(git -C "$root" rev-parse --verify HEAD)
check_clean() {
    [[ $(git -C "$root" rev-parse HEAD) == "$current" ]] || fail 'HEAD changed; preview again'
    [[ -z $(git -C "$root" status --porcelain=v1 --untracked-files=all -- "$pathspec") ]] || fail 'Selected scope contains local changes; commit or preserve them first'
}
check_clean
changes=$(git -C "$root" diff --no-renames --name-status "$current" "$old" -- "$pathspec")
[[ -n $changes ]] || { echo 'No tracked changes in the selected scope'; exit 0; }
# Only M changes are supported. Refuse additions, removals and type changes:
# this prevents clobbering ignored files and preserves unrelated local content.
while IFS=$'\t' read -r status name; do
    [[ $status == M ]] || fail "Scope includes a structural change ($status $name); review it manually or select a narrower path"
done <<< "$changes"
printf 'Current HEAD: %s\nRestore from: %s\nScope: %s\n' "$current" "$old" "$scope"
git -C "$root" --no-pager diff --no-ext-diff --stat "$current" "$old" -- "$pathspec"
git -C "$root" --no-pager diff --no-ext-diff "$current" "$old" -- "$pathspec"
[[ $action == restore ]] || exit 0
read -r -p 'Type restore to update these tracked working-tree files: ' answer
[[ $answer == restore ]] || fail 'Cancelled'
check_clean
git -C "$root" restore --source="$old" --worktree -- "$pathspec"
printf 'Restored selected source files; HEAD and index remain unchanged.\n'
git -C "$root" --no-pager status --short -- "$pathspec"
printf 'Review the diff and run ./check.sh --all before applying; use a TTY for linked shell changes.\n'
printf 'The original committed files remain available from %s. No push was performed.\n' "$current"

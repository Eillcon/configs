#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/../.."
tmp=$(mktemp -d)
trap 'rm -rf -- "$tmp"' EXIT
# check.sh deliberately runs with a temporary HOME and no session.
mkdir -p "$tmp/repo/linux" "$tmp/repo/other"
cp config-recovery.sh "$tmp/repo/linux/"
cd "$tmp/repo"
git init -q
git config user.name 'Recovery test'
git config user.email 'recovery@example.invalid'
printf 'old\n' > linux/file
printf 'other old\n' > other/file
git add .
git commit -qm old
old=$(git rev-parse HEAD)
printf 'new\n' > linux/file
printf 'other new\n' > other/file
printf 'added\n' > linux/added
git add .
git commit -qm new
new=$(git rev-parse HEAD)
linux/config-recovery.sh preview "$old" file > "$tmp/preview"
grep -q 'old' "$tmp/preview"
grep -qx new linux/file
if linux/config-recovery.sh preview "$old"; then exit 1; fi
if linux/config-recovery.sh restore "$old" file <<< cancel; then exit 1; fi
grep -qx new linux/file
printf 'local change\n' >> linux/file
if linux/config-recovery.sh restore "$old" file <<< restore; then exit 1; fi
grep -q 'local change' linux/file
git restore -- linux/file
printf 'unrelated edit\n' >> other/file
linux/config-recovery.sh restore "$old" file <<< restore
grep -qx old linux/file
grep -q 'unrelated edit' other/file
[[ $(git rev-parse HEAD) == "$new" ]]
git diff --cached --quiet
if linux/config-recovery.sh preview "$old" ../other; then exit 1; fi
echo 'Configuration rollback preview, cancellation, dirty-scope protection and isolated restore passed'

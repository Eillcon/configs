#!/usr/bin/env bash
set -euo pipefail
cd -- "$(dirname -- "$0")"
source tools/common.sh
case ${1:-status} in
    status) git status --short --branch ;;
    diff) exec ./install.sh --diff ;;
    capture)
        out=$ROOT/.local/noctalia.export.toml
        [[ ! -L $ROOT/.local && ! -e $out && ! -L $out ]] || die 'Review or move the previous export first'
        umask 077
        mkdir -p -- "$ROOT/.local"
        tmp=$(mktemp "$ROOT/.local/export-XXXXXXXX")
        trap 'rm -f -- "$tmp"' EXIT
        noctalia config export --credentials omit > "$tmp"
        noctalia config validate "$tmp"
        mv -n -- "$tmp" "$out"
        printf 'Private export: %s\nReview secrets and machine fields; merge portable values into linux/desktop/noctalia/config.toml. Never commit raw exports.\n' "$out" ;;
    pull)
        [[ -z $(git status --porcelain) ]] || die 'Review and commit changes before pulling'
        git pull --ff-only
        printf 'Review ./install.sh --diff and apply with ./install.sh --config-only. GUI overrides remain local.\n' ;;
    push)
        [[ -z $(git status --porcelain) ]] || die 'Review and commit changes first'
        git push ;;
    *) die 'Usage: ./sync.sh [status|diff|capture|pull|push]' ;;
esac

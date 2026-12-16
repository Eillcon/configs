#!/usr/bin/env bash
# Test source templates without touching session IPC or live terminals.
set -euo pipefail
cd "$(dirname "$0")"
if (( $# > 1 )) || [[ $# == 1 && $1 != --all ]]; then
    echo 'Usage: ./check.sh [--all]' >&2
    exit 2
fi
tmp=$(mktemp -d)
trap 'rm -rf -- "$tmp"' EXIT
export HOME="$tmp" XDG_CONFIG_HOME="$tmp/.config" XDG_STATE_HOME="$tmp/.local/state" XDG_CACHE_HOME="$tmp/.cache"
chezmoi --mode file --source "$PWD/chezmoi" --destination "$HOME" apply
chezmoi --mode file --source "$PWD/chezmoi" --destination "$HOME" verify
python -B -c 'import ast, sys; [ast.parse(open(p).read()) for p in sys.argv[1:]]' "$HOME/.local/bin/display-settings" "$HOME/.local/bin/desktop-tool" "$HOME/.local/bin/controller-stream" "$HOME/.local/bin/cl-copy"
python -m json.tool "$XDG_CONFIG_HOME/quickshell/desktop.json" >/dev/null
cc -std=c17 -O2 -Wall -Wextra -Wpedantic -Werror theme-engine/theme.c -o "$tmp/theme"
for file in "$XDG_CONFIG_HOME"/quickshell/*.qml; do
    /usr/lib/qt6/bin/qmlformat "$file" >/dev/null
done
for file in "$HOME/.zshrc" "$XDG_CONFIG_HOME"/zsh/*.zsh; do zsh -n "$file"; done
# This must validate before a theme has been generated in the temporary home.
mango -p -c "$XDG_CONFIG_HOME/mango/rescue.conf"
foot --check-config --config=/dev/null
for name in f40 iss pantheon; do
    for file in "$XDG_CONFIG_HOME"/themes/templates/*; do
        "$tmp/theme" render "$name" "$file" > "$tmp/${file##*/}"
    done
    jq -e --arg name "$name" '.id == $name and (.accent | test("^#[A-Fa-f0-9]{6}$"))' "$tmp/quickshell.json" >/dev/null
    cp "$tmp/mango.conf" "$XDG_CONFIG_HOME/mango/theme.conf"
    cp "$tmp/foot.ini" "$XDG_CONFIG_HOME/foot/theme.ini"
    mango -p -c "$XDG_CONFIG_HOME/mango/config.conf"
    foot --check-config --config="$XDG_CONFIG_HOME/foot/foot.ini"
    echo "$name passed"
done
if "$tmp/theme" show missing 2>/dev/null; then exit 1; fi
for invalid in '{{ missing }}' '{{ colors.accent'; do
    if "$tmp/theme" render f40 <<< "$invalid" 2>/dev/null; then exit 1; fi
done
echo 'Invalid input rejected'

# Bootstrap calls the default checks, so only run the extended suites explicitly.
if [[ ${1:-} == --all ]]; then
    export THEME_OFFLINE=1 XDG_RUNTIME_DIR="$tmp/runtime"
    mkdir -m 700 "$XDG_RUNTIME_DIR"
    unset WAYLAND_DISPLAY DISPLAY MANGO_INSTANCE_SIGNATURE DBUS_SESSION_BUS_ADDRESS
    bash tests/A/backup.sh
    bash tests/A/recovery.sh
    for suite in A B C; do
        echo "Running tests/$suite"
        bash "tests/$suite/run.sh"
    done
fi

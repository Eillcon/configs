#!/usr/bin/env bash
set -euo pipefail
cd -- "$(dirname -- "$0")/.."
source tools/common.sh
source tools/deploy.sh
require_chezmoi
# Work entirely in an isolated fake home, including the actual Chezmoi destination.
workspace
export HOME=$WORK/home
mkdir -p "$HOME"
unset XDG_CONFIG_HOME XDG_STATE_HOME
CFG=$HOME/.config
BIN=$HOME/.local/bin
STATE=$HOME/.local/state/personal-desktop
load_selection
load_packages
[[ ${NATIVE[chezmoi]+yes} && ${NATIVE[mangowm]+yes} && ${NATIVE[noctalia]+yes} ]]
[[ ! ${NATIVE[python]+yes} && ! ${NATIVE[quickshell]+yes} ]]
build_source
preflight
cm_setup
"${CM[@]}" --force apply
test -f "$CFG/mango/config.conf"
test -f "$CFG/noctalia/config.toml"
test -x "$BIN/desktopctl"
grep -q '^gap_inner_horizontal=1$' "$CFG/mango/config.conf"
grep -q '^source=~/.config/mango/noctalia.conf$' "$CFG/mango/config.conf"
grep -q 'noctalia/notes' "$CFG/noctalia/config.toml"
toml "$CFG/noctalia/config.toml" '{{ if not $m.dock.enabled }}ok{{ else }}{{ fail "Dock should be disabled" }}{{ end }}' | grep -qx ok
if [[ ${SEEN[foot]+yes} ]]; then
    grep -q '^include=~/.config/foot/themes/noctalia$' "$CFG/foot/foot.ini"
    printf '# Test generated palette\n' > "$CFG/foot/themes/noctalia"
    "${CM[@]}" --force apply
    grep -qx '# Test generated palette' "$CFG/foot/themes/noctalia"
fi
# No package selection implies no deployment of inactive alternatives.
if [[ ! ${SEEN[nvim]+yes} ]]; then [[ ! -e $CFG/nvim ]]; fi
printf 'Shell syntax, manifests, real isolated Chezmoi application and generated-file preservation passed.\n'

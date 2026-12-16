#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/../.."
tmp=$(mktemp -d)
trap 'rm -rf -- "$tmp"' EXIT
export HOME="$tmp/home" XDG_CONFIG_HOME="$tmp/home/.config" XDG_STATE_HOME="$tmp/home/.local/state"
export XDG_CACHE_HOME="$HOME/.cache" THEME_OFFLINE=1
unset WAYLAND_DISPLAY DISPLAY MANGO_INSTANCE_SIGNATURE DBUS_SESSION_BUS_ADDRESS
mkdir -p "$tmp/project" "$HOME/.local/bin"
export CONFIGS_COPY_MODE=1
cp -a bootstrap.sh link-configs.sh check.sh chezmoi packages theme-engine "$tmp/project"
cd "$tmp/project"
grep -q THEME_OFFLINE theme-engine/theme.c
reject() {
    if ./bootstrap.sh "$@" >"$tmp/log" 2>&1; then
        echo "Expected refusal: $*" >&2
        exit 1
    fi
}
bin="$HOME/.local/bin"
state="$XDG_STATE_HOME/linux-desktop"
echo keep > "$bin/quickshell"
reject
grep -qx keep "$bin/quickshell"
mv "$bin/quickshell" "$tmp/keep"
ln -s missing "$bin/qs"
reject
[[ -L $bin/qs ]]
unlink "$bin/qs"
mkdir -p "$HOME/.config" "$tmp/elsewhere"
ln -s "$tmp/elsewhere" "$HOME/.config/mango"
reject
[[ ! -e $tmp/elsewhere/config.conf && ! -e $HOME/.zshrc ]]
unlink "$HOME/.config/mango"
HOME="$HOME/" reject
mkdir -p "$HOME/.config/hypr"
ln -s missing "$HOME/.config/hypr/hyprlock.conf"
reject
unlink "$HOME/.config/hypr/hyprlock.conf"
echo 'Collision checks passed'

./bootstrap.sh
[[ $("$bin/theme" current) == pantheon && -f $state/installed ]]
# Reproduce interruption after generation but before marker publication.
mv "$state/installed" "$state/installing"
mv "$bin/quickshell" "$tmp/wrapper"
echo keep >> "$HOME/.zshrc"
reject
grep -qx keep "$HOME/.zshrc"
[[ ! -e $bin/quickshell ]]
cp chezmoi/dot_zshrc "$HOME/.zshrc"
./bootstrap.sh
cmp "$bin/quickshell" "$tmp/wrapper"
"$bin/theme" apply iss
./bootstrap.sh
[[ $("$bin/theme" current) == iss ]]
echo 'Initial installation, interrupted recovery and rerun passed'

generated=("$HOME"/.config/{starship.toml,hypr/hyprlock.conf,foot/theme.ini,mango/theme.conf,themes/{active.json,current,gtk3.css,gtk4.css,qt6ct.conf,.brave-theme/manifest.json}})
sha256sum "${generated[@]}" > "$tmp/generated"
echo '# source edit' >> chezmoi/dot_zshrc
echo '# destination edit' >> "$HOME/.zshrc"
echo '# component edit' >> "$HOME/.config/zsh/aliases.zsh"
echo '# full edit' >> "$HOME/.config/mango/config.conf"
reject restore .zshrc <<< cancel
grep -q 'source edit' "$tmp/log"
grep -q 'destination edit' "$HOME/.zshrc"
reject restore ../outside <<< restore
./bootstrap.sh restore .zshrc <<< restore > "$tmp/log"
cmp chezmoi/dot_zshrc "$HOME/.zshrc"
grep -q 'source edit' chezmoi/dot_zshrc
grep -q 'destination edit' "$state"/restore.*/.zshrc
grep -q 'component edit' "$HOME/.config/zsh/aliases.zsh"
./bootstrap.sh restore .config/zsh <<< restore > "$tmp/log"
cmp chezmoi/dot_config/zsh/aliases.zsh "$HOME/.config/zsh/aliases.zsh"
sha256sum --quiet -c "$tmp/generated"
mv "$HOME/.config/zsh" "$tmp/missing"
./bootstrap.sh restore .config/zsh <<< restore > "$tmp/log"
cmp chezmoi/dot_config/zsh/aliases.zsh "$HOME/.config/zsh/aliases.zsh"
grep -q 'full edit' "$HOME/.config/mango/config.conf"
./bootstrap.sh restore <<< restore > "$tmp/log"
cmp chezmoi/dot_config/mango/config.conf "$HOME/.config/mango/config.conf"
[[ $("$bin/theme" current) == iss ]]
sha256sum --quiet -c "$tmp/generated"
echo 'Preview, cancellation, backups, file, component and full restore passed'

unset CONFIGS_COPY_MODE
source ./link-configs.sh
link_configs "$HOME/.zshrc" "$HOME/.config/mango/config.conf" "$HOME/.config/foot/foot.ini"
[[ -L $HOME/.zshrc && -L $HOME/.config/mango/config.conf && -L $HOME/.config/foot/foot.ini ]]
[[ ! -L $HOME/.config/themes/style.toml && ! -L $HOME/.config/mango/theme.conf ]]
./bootstrap.sh
[[ -L $HOME/.zshrc && -L $HOME/.config/quickshell/shell.qml && ! -L $HOME/.config/themes/style.toml ]]
echo "# link test" >> chezmoi/dot_zshrc
grep -qx "# link test" "$HOME/.zshrc"
./bootstrap.sh restore .zshrc <<< restore
[[ -L $HOME/.zshrc ]]
[[ $(readlink "$HOME/.zshrc") == "$PWD/chezmoi/dot_zshrc" ]]
echo "Static link deployment and restore passed"

#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/../.."
tmp=$(mktemp -d)
trap 'rm -rf -- "$tmp"' EXIT
export HOME="$tmp" XDG_CONFIG_HOME="$tmp/.config" THEME_OFFLINE=1
unset MANGO_INSTANCE_SIGNATURE XDG_RUNTIME_DIR DBUS_SESSION_BUS_ADDRESS WAYLAND_DISPLAY DISPLAY FAIL_LAST SIMULATE_LIVE_FAILURE
mkdir "$XDG_CONFIG_HOME"
cp -R chezmoi/dot_config/themes "$XDG_CONFIG_HOME/"
theme="$tmp/theme"
cc -std=c17 -O2 -Wall -Wextra -Wpedantic -Werror theme-engine/theme.c tests/B/isolate.c \
    -Wl,--wrap=fork,--wrap=opendir,--wrap=renameat2 -o "$theme"
cd "$XDG_CONFIG_HOME"
files=(mango/theme.conf foot/theme.ini starship.toml hypr/hyprlock.conf themes/active.json themes/gtk3.css themes/gtk4.css themes/qt6ct.conf themes/.brave-theme/manifest.json themes/current)
rejected() {
    local status=0
    "$theme" "$@" >"$tmp/out" 2>"$tmp/error" || status=$?
    if [[ "$status" != 1 || ! -s "$tmp/error" ]]; then
        echo "Unexpected status $status or missing diagnostic for $*" >&2
        exit 1
    fi
}
verify() {
    [[ "$("$theme" current)" == "$1" ]]
    sha256sum --check --quiet "$tmp/$1.sha"
    jq -e --arg id "$1" '.id == $id and .wallpaper == "wallpaper.webp"' themes/active.json >/dev/null
}
[[ "$("$theme" list)" == $'f40\niss\npantheon' ]]
[[ "$("$theme" render f40 <<< '{{ colors.accent:rgb }} {{ effects.blur:bool }}')" == "E36C4B 1" ]]
FAIL_LAST=1 rejected apply iss
for f in "${files[@]}"; do [[ ! -e "$f" ]]; done
for name in f40 iss pantheon; do
    "$theme" show "$name" | grep "theme_id = $name"
    "$theme" apply "$name"
    for f in "${files[@]}"; do [[ "$(stat -c %a "$f")" == 600 ]]; done
    sha256sum "${files[@]}" > "$tmp/$name.sha"
    "$theme" reload
    verify "$name"
done
FAIL_LAST=1 rejected apply f40
grep -q '/themes/current' "$tmp/error"
verify pantheon
for name in '' . .. ../iss /tmp missing 'bad id'; do rejected apply "$name"; done
printf -v long_id '%0255d' 0
cp -R themes/iss "themes/$long_id"
"$theme" apply "$long_id" >/dev/null
"$theme" reload >/dev/null
[[ "$("$theme" current)" == "$long_id" ]]
mv "themes/$long_id" "$tmp/long"
printf 'f40\0iss\n' > themes/current
rejected reload
printf 'iss\rf40\n' > themes/current
rejected reload
"$theme" apply pantheon >/dev/null
verify pantheon
ln -s iss themes/alias
rejected apply alias
[[ "$("$theme" list)" == $'f40\niss\npantheon' ]]

bad_edit() {
    cp "$1" "$tmp/orig"
    sed -i "$2" "$1"
    rejected apply iss
    mv "$tmp/orig" "$1"
    verify pantheon
}
for edit in 's/interface_size = 10/interface_size = 0/' 's/gap = 2/gap = 02/' \
    's/padding = 10/padding = -1/' 's/0.8/1.1/' 's/true/yes/' 's/Noto Sans/Noto"Sans/' \
    's/Noto Sans/Noto\\\\Sans/' 's/Noto Sans/Noto\tSans/' '/^gap =/p'; do
    bad_edit themes/style.toml "$edit"
done
for edit in 's/#121820/#12182Z/' 's|wallpaper.webp|../file|' 's|wallpaper.webp|/etc/passwd|' \
    '$a[geometry]\ngap = 1' '/^accent =/p'; do
    bad_edit themes/iss/palette.toml "$edit"
done
bad_edit themes/templates/quickshell.json 's/theme_id/missing/'
for f in themes/iss/wallpaper.webp themes/templates/starship.toml themes/iss/palette.toml foot/theme.ini foot; do
    mv "$f" "$tmp/held"
    ln -s "$tmp/held" "$f"
    rejected apply iss
    unlink "$f"
    if [[ "$f" == themes/* ]]; then rejected apply iss; fi
    mv "$tmp/held" "$f"
    verify pantheon
done
cp themes/iss/palette.toml "$tmp/palette"
for i in {1..37}; do echo "extra$i = \"#123456\"" >> themes/iss/palette.toml; done
"$theme" show iss > /dev/null
echo 'excess = "#123456"' >> themes/iss/palette.toml
rejected apply iss
mv "$tmp/palette" themes/iss/palette.toml
verify pantheon
pids=()
for i in {1..10}; do
    for name in f40 iss pantheon; do
        "$theme" apply "$name" >/dev/null &
        pids+=("$!")
    done
done
for pid in "${pids[@]}"; do wait "$pid"; done
verify "$("$theme" current)"
THEME_OFFLINE=0 MANGO_INSTANCE_SIGNATURE=dummy SIMULATE_LIVE_FAILURE=1 "$theme" apply iss 2>"$tmp/report"
grep -q 'Mango reload unavailable' "$tmp/report"
grep -q 'live Foot update unavailable' "$tmp/report"
verify iss
[[ -z "$(find . -type f -name '*.??????' ! -name 'palette.toml')" ]]
for name in f40 iss pantheon; do
    "$theme" apply "$name"
    verify "$name"
    cmp themes/gtk3.css <("$theme" render "$name" themes/templates/gtk3.css)
    cmp themes/gtk4.css <("$theme" render "$name" themes/templates/gtk4.css)
    cmp themes/qt6ct.conf <("$theme" render "$name" themes/templates/qt6ct.conf)
    cmp themes/.brave-theme/manifest.json <("$theme" render "$name" themes/templates/brave.json)
    jq -e '(.theme.colors | length) >= 8 and ([.theme.colors[] | length == 3 and all(.[]; type=="number" and .>=0 and .<=255)] | all)' themes/.brave-theme/manifest.json >/dev/null
    python -c 'import configparser,re; c=configparser.ConfigParser(); c.read("themes/qt6ct.conf"); assert all(len(v.split(","))==22 and all(re.fullmatch(r"#[0-9a-fA-F]{8}", x.strip()) for x in v.split(",")) for v in c["ColorScheme"].values())'
done
[[ "$("$theme" render f40 <<< '{{ colors.accent:rgbcsv }}')" == "227, 108, 75" ]]
[[ ! -e gtk-3.0/gtk.css && ! -e gtk-4.0/gtk.css && ! -e qt6ct/qt6ct.conf ]]
echo "Theme isolation, validation, concurrency, application palette generation and rollback passed"

[[ ! -e yazi/theme.toml ]]
mkdir -p yazi
printf "enabled\n" > yazi/.configs-theme
"$theme" apply f40
cmp yazi/theme.toml <("$theme" render f40 themes/templates/yazi.toml)
cp yazi/theme.toml "$tmp/yazi-before"
FAIL_LAST=1 rejected apply iss
cmp yazi/theme.toml "$tmp/yazi-before"
"$theme" apply iss
cmp yazi/theme.toml <("$theme" render iss themes/templates/yazi.toml)
rm yazi/.configs-theme
"$theme" apply pantheon
cmp yazi/theme.toml <("$theme" render iss themes/templates/yazi.toml)
echo "Optional Yazi palette and rollback passed"

# Optional editor theme: never modify settings; leave output alone when disabled.
[[ ! -e zed/themes/configs-desktop.json ]]
mkdir -p zed/themes
printf 'preserve\n' > zed/settings.json
printf 'enabled\n' > zed/themes/.configs-theme
"$theme" apply f40
cmp zed/themes/configs-desktop.json <("$theme" render f40 themes/templates/zed.json)
jq -e '.themes[0].name == "Configs Desktop" and (.themes[0].style["editor.background"] | test("^#[a-fA-F0-9]{6}$"))' zed/themes/configs-desktop.json
cp zed/themes/configs-desktop.json "$tmp/zed-before"
FAIL_LAST=1 rejected apply iss
cmp zed/themes/configs-desktop.json "$tmp/zed-before"
"$theme" apply iss
cmp zed/themes/configs-desktop.json <("$theme" render iss themes/templates/zed.json)
grep -qx preserve zed/settings.json
rm zed/themes/.configs-theme
"$theme" apply pantheon
cmp zed/themes/configs-desktop.json <("$theme" render iss themes/templates/zed.json)
echo "Optional Zed palette and rollback passed"

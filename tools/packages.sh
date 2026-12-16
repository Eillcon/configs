#!/usr/bin/env bash
arch_only() {
    local ID= ID_LIKE=
    . /etc/os-release
    [[ $ID == arch || $ID == cachyos || " $ID_LIKE " == *' arch '* ]] && command -v pacman >/dev/null || die 'Unsupported distro: no installation performed'
    (( EUID != 0 )) || die 'Run as your regular user'
}
install_packages() {
    local name dir answer
    if [[ ${NATIVE[steam]+yes} ]]; then
        pacman-conf --repo-list | grep -qx multilib || die 'Steam selected but multilib is disabled. Enable it or remove Steam from defaults.toml.'
    fi
    sudo pacman -Syu --needed "${!NATIVE[@]}"
    for name in "${!AUR[@]}"; do
        if pacman -Q "$name" >/dev/null 2>&1; then continue; fi
        dir=$WORK/aur-$name
        git clone --depth 1 "https://aur.archlinux.org/$name.git" "$dir"
        git -C "$dir" ls-files
        cat "$dir/PKGBUILD"
        read -r -p "Review package sources. Type install to build $name: " answer
        [[ $answer == install ]] || die 'AUR build cancelled'
        (cd "$dir" && makepkg -si)
    done
}
ensure_plugins() {
    local fetch=$1 rows key rev url dirs ids extras dir dest marker expected checkout output
    rows=$(plugin_rows)
    while IFS='|' read -r key rev url dirs ids extras; do
        [[ -n $key ]] || continue
        name_ok "$key" && [[ $rev =~ ^[a-f0-9]{40}$ && $url =~ ^https://github.com/noctalia-dev/(official|community)-plugins$ ]] || die 'Invalid plugin pin'
        dest=$HOME/.local/share/personal-desktop/plugins/$key-${rev:0:12}
        marker=$dest/.revision
        safe_target "$marker"
        expected=$(printf '%s\n' "$rev" $dirs)
        if [[ -f $marker ]]; then
            [[ $(cat "$marker") == "$expected" ]] || die "Mismatched plugin revision: $dest"
            for dir in $dirs; do
                name_ok "$dir" || die 'Invalid plugin directory'
                safe_target "$dest/$dir/plugin.toml"
                [[ -f $dest/$dir/plugin.toml ]] || die "Missing plugin: $dir"
            done
            continue
        fi
        [[ $fetch == yes ]] || die 'Pinned plugins missing; run ./install.sh --apply'
        [[ ! -e $dest && ! -L $dest ]] || die "Unmanaged plugin destination: $dest"
        checkout=$WORK/plugin-$key
        output=$WORK/selected-$key
        git init -q "$checkout"
        git -C "$checkout" fetch --depth=1 "$url" "$rev"
        git -C "$checkout" checkout --detach FETCH_HEAD
        [[ $(git -C "$checkout" rev-parse HEAD) == "$rev" ]] || die 'Plugin revision mismatch'
        mkdir -p "$output"
        for dir in $dirs; do
            name_ok "$dir" || die 'Invalid plugin directory'
            [[ -f $checkout/$dir/plugin.toml && -z $(find "$checkout/$dir" -type l -print -quit) ]] || die "Invalid plugin source: $dir"
            cp -a -- "$checkout/$dir" "$output/"
        done
        printf '%s' "$expected" > "$output/.revision"
        mkdir -p -- "${dest%/*}"
        mv -T -- "$output" "$dest"
    done <<< "$rows"
}

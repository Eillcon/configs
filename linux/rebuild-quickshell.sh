#!/usr/bin/env bash
# Optional user-local fallback for the Arch Quickshell 0.3.2 package.
set -euo pipefail
if /usr/bin/quickshell --private-check-compat >/dev/null 2>&1; then
    echo 'Packaged Quickshell already matches Qt.'
    exit 0
fi
[[ $(/usr/bin/quickshell --version) == "Quickshell 0.3.2 "* ]] || {
    echo 'Review source version and checksum for this package release.' >&2
    exit 1
}
pacman -T base-devel cli11 cmake ninja qt6-shadertools spirv-tools vulkan-headers wayland-protocols
tmp=$(mktemp -d)
trap 'rm -rf -- "$tmp"' EXIT
cd "$tmp"
curl -fsSL https://git.outfoxxed.me/quickshell/quickshell/archive/v0.3.2.tar.gz -o qs.tar.gz
# Arch PKGBUILD 0.3.2-1
echo 'f14115a73c9fff6aa6399f924b632e88c3ce2cead2657f814a7825341f35baad  qs.tar.gz' | sha256sum -c
tar xf qs.tar.gz
cmake -S quickshell -B build -G Ninja -DCMAKE_BUILD_TYPE=Release \
    -DCMAKE_CXX_FLAGS_RELEASE="-O2 -DNDEBUG" -DDISTRIBUTOR="Local Arch rebuild" \
    -DCRASH_REPORTER=Off -DCMAKE_INSTALL_PREFIX=/usr -DINSTALL_QML_PREFIX=lib/qt6/qml
cmake --build build --parallel "${JOBS:-4}"
DESTDIR="$tmp/stage" cmake --install build --strip
stage/usr/bin/quickshell --private-check-compat
target="$HOME/.local/libexec/quickshell"
install -Dm755 stage/usr/bin/quickshell "$target.new"
mv -f "$target.new" "$target"
"$target" -Vv

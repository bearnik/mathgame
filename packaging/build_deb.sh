#!/bin/sh
# Builds an Ubuntu/Debian .deb for TheMathGame into dist/.
#
#   packaging/build_deb.sh            build the game if needed, then the .deb
#   packaging/build_deb.sh --no-build use the existing ./themathgame binary
#
# Requirements: dpkg-deb, the `blood` compiler on PATH (unless --no-build), and
# wgpu-native v29's libwgpu_native.so in /usr/local/lib (or $WGPU_NATIVE_SO).
set -eu

here=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
root=$(dirname "$here")
cd "$root"

version=$(sed -n 's/.*version: "\([^"]*\)".*/\1/p' package.blood)
pkg=themathgame
arch=amd64
out="$root/dist/${pkg}_${version}_${arch}.deb"

if [ "${1:-}" != "--no-build" ]; then
    blood build -o "$root/themathgame"
fi

stage=$(mktemp -d)
trap 'rm -rf "$stage"' EXIT

install -d "$stage/DEBIAN" \
    "$stage/usr/bin" \
    "$stage/usr/lib/$pkg" \
    "$stage/usr/local/lib" \
    "$stage/usr/share/applications" \
    "$stage/usr/share/icons/hicolor/128x128/apps" \
    "$stage/usr/share/doc/$pkg"

# Game files: the binary, its assets and the levels travel together in /usr/lib/<pkg>.
install -m 755 themathgame "$stage/usr/lib/$pkg/themathgame"
cp -r assets levels "$stage/usr/lib/$pkg/"
find "$stage/usr/lib/$pkg/assets" "$stage/usr/lib/$pkg/levels" -type d -exec chmod 755 {} +
find "$stage/usr/lib/$pkg/assets" "$stage/usr/lib/$pkg/levels" -type f -exec chmod 644 {} +

# wgpu-native v29 is not packaged by Ubuntu; the binary's RUNPATH is /usr/local/lib.
wgpu=${WGPU_NATIVE_SO:-/usr/local/lib/libwgpu_native.so}
if [ ! -f "$wgpu" ]; then
    echo "missing $wgpu (install wgpu-native v29, or set WGPU_NATIVE_SO)" >&2
    exit 1
fi
install -m 755 "$wgpu" "$stage/usr/local/lib/libwgpu_native.so"

# Launcher, desktop entry and icon.
ln -s "../lib/$pkg/themathgame" "$stage/usr/bin/themathgame"
install -m 644 "$here/themathgame.desktop" "$stage/usr/share/applications/themathgame.desktop"
install -m 644 assets/tiles/set1_4.png "$stage/usr/share/icons/hicolor/128x128/apps/themathgame.png"
install -m 644 README.md "$stage/usr/share/doc/$pkg/README.md"
install -m 644 "$here/copyright" "$stage/usr/share/doc/$pkg/copyright"
install -m 644 LICENSE "$stage/usr/share/doc/$pkg/LICENSE"
install -m 755 "$here/postinst" "$stage/DEBIAN/postinst"
install -m 755 "$here/postrm" "$stage/DEBIAN/postrm"

size=$(du -sk "$stage" | cut -f1)
cat > "$stage/DEBIAN/control" <<EOF
Package: $pkg
Version: $version
Section: games
Priority: optional
Architecture: $arch
Depends: libc6 (>= 2.38), libwayland-client0, libxkbcommon0, libxcb1, libxcb-randr0, libharfbuzz0b, libfontconfig1, libfreetype6, libvulkan1
Recommends: pipewire-bin, mesa-vulkan-drivers
Installed-Size: $size
Maintainer: Nikolay Dinchev <bearnik@users.noreply.github.com>
Description: Math game for 1st graders: solve the falling brick wall
 TheMathGame shows math problems as a wall of bricks that drops in from the
 top of the window. Every column is one equation (a op b = ?) read top to
 bottom: click the ? brick, type the answer and press Enter -- a wrong answer
 turns the brick red, a right answer shatters the whole column. Solve every
 column to complete the level; when a level finishes the next wall is loaded
 from levels/level_N.json or generated fresh.
 .
 Built with the Blood language and its native ui toolkit (wgpu/Vulkan).
EOF

mkdir -p "$root/dist"
dpkg-deb --root-owner-group --build "$stage" "$out"
echo "built $out"

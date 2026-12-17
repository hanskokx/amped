#!/bin/sh
# Builds an AppImage, and leaves the AppDir it was made from in <out>/AppDir
# (the Flatpak is built from that too). libmpv, which the player loads at run
# time, is bundled with what it needs.
#
#   tool/release/package_appimage.sh 0.1.0 build/linux/x64/release/bundle out-dir
set -eu
version=$1
bundle=$2
out=$3
here=$(cd "$(dirname "$0")/../.." && pwd)
tools=$(mktemp -d)
trap 'rm -rf "$tools"' EXIT

base=https://github.com/linuxdeploy/linuxdeploy/releases/download/continuous
curl -fsSL -o "$tools/linuxdeploy" "$base/linuxdeploy-$(uname -m).AppImage"
curl -fsSL -o "$tools/linuxdeploy-plugin-appimage" \
  https://github.com/linuxdeploy/linuxdeploy-plugin-appimage/releases/download/continuous/linuxdeploy-plugin-appimage-$(uname -m).AppImage
chmod +x "$tools/linuxdeploy" "$tools/linuxdeploy-plugin-appimage"

mkdir -p "$out"
appdir="$out/AppDir"
rm -rf "$appdir"
mkdir -p "$appdir/usr/bin"
cp -R "$bundle"/. "$appdir/usr/bin/"

mpv=$(ldconfig -p | awk '/libmpv\.so\.[0-9]+ /{print $NF; exit}')
[ -n "$mpv" ] || { echo "libmpv is not installed" >&2; exit 1; }

# AppImages cannot be run directly on a runner without FUSE.
export APPIMAGE_EXTRACT_AND_RUN=1
export PATH="$tools:$PATH"
export LINUXDEPLOY_OUTPUT_VERSION="$version"
export ARCH=$(uname -m)
(cd "$out" && "$tools/linuxdeploy" --appdir AppDir \
  --executable AppDir/usr/bin/amped \
  --library "$mpv" \
  --desktop-file "$here/linux/com.ampedplayer.amped.desktop" \
  --icon-file "$here/linux/com.ampedplayer.amped.png")

# Dart's native assets (the audio engine, SQLite and others) are opened by
# name, from beside the Flutter engine. linuxdeploy copied the engine to
# usr/lib but not these, which nothing links to. A library it did put there,
# for libmpv, is kept.
python3 - "$appdir/usr" <<'EOF'
import json, os, shutil, sys

usr = sys.argv[1]
with open(usr + "/bin/data/flutter_assets/NativeAssetsManifest.json") as file:
    targets = json.load(file)["native-assets"]
for assets in targets.values():
    for _, name in assets.values():
        if not os.path.exists(f"{usr}/lib/{name}"):
            shutil.copy2(f"{usr}/bin/lib/{name}", f"{usr}/lib/{name}")
            print("Added native asset", name)
EOF

(cd "$out" && "$tools/linuxdeploy-plugin-appimage" --appdir AppDir)
ls "$out"

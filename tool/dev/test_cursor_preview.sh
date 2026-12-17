#!/bin/sh
# Builds and runs the parser tests of the macOS cursor previewer.
set -e
cd "$(dirname "$0")/../../macos"
out="$(mktemp -d)"
clang -fobjc-arc -ICursorPreviewShared \
  CursorPreviewShared/AmpedCursorImage.m CursorPreviewTests/cursor_image_test.m \
  -framework Foundation -framework ImageIO -framework CoreGraphics \
  -framework UniformTypeIdentifiers -o "$out/cursor_test"
"$out/cursor_test"
rm -rf "$out"

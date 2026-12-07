#!/usr/bin/env bash
# Builds the visualizer studio, a Flutter web app, into web/studio_app/ for the
# site to serve. The studio page's own script (studio_boot.js, made here from
# Flutter's) starts it inside the page.
#
# Run it from anywhere; it needs Flutter on the path.
set -euo pipefail

website="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
app="$website/studio_app"
out="$website/web/studio_app"

# The presets that come with Amped are the app's own files.
mkdir -p "$app/assets/visualizers"
rm -f "$app/assets/visualizers/"*.ampvis
cp "$website/../assets/visualizers/"*.ampvis "$app/assets/visualizers/"

cd "$app"
flutter pub get
flutter build web --release --no-web-resources-cdn --no-wasm-dry-run \
  --base-href /studio_app/

rm -rf "$out"
mkdir -p "$out"
cp -R build/web/assets build/web/canvaskit build/web/flutter.js \
  build/web/main.dart.js build/web/version.json "$out/"
# The studio is built for dart2js and CanvasKit alone.
rm -rf "$out/canvaskit/"skwasm* "$out/canvaskit/"wimp* "$out/canvaskit/webparagraph"

# Flutter's own script starts the app full screen; this starts it in the
# page's host element instead.
sed '/^_flutter.loader.load(/,$d' build/web/flutter_bootstrap.js >"$out/studio_boot.js"
cat >>"$out/studio_boot.js" <<'JS'

_flutter.loader.load({
  config: {
    entrypointBaseUrl: "/studio_app/",
    canvasKitBaseUrl: "/studio_app/canvaskit/",
  },
  onEntrypointLoaded: async (engineInitializer) => {
    const app = await engineInitializer.initializeEngine({
      hostElement: document.getElementById("studio-host"),
      assetBase: "/studio_app/",
      canvasKitBaseUrl: "/studio_app/canvaskit/",
    });
    await app.runApp();
  },
});
JS

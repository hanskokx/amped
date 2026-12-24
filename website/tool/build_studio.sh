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

cd "$app"
flutter pub get
# Wasm first: browsers that can run it get main.dart.wasm and skwasm, which are
# much smaller than dart2js and CanvasKit. Flutter's loader falls back to
# main.dart.js and CanvasKit for the rest, so both builds are copied.
flutter build web --release --wasm --no-web-resources-cdn \
  --base-href /studio_app/

rm -rf "$out"
mkdir -p "$out/files"
cp -R build/web/assets build/web/canvaskit build/web/flutter.js \
  build/web/main.dart.js build/web/main.dart.mjs build/web/main.dart.wasm \
  build/web/version.json "$out/files/"
# The studio doesn't use the Wimp renderer, so its files are left out.
rm -rf "$out/files/canvaskit/"wimp*

# The files go in a folder named after their contents, so a new build has new
# addresses and browsers can keep them for hours (see app.yaml). Only
# studio_boot.js, which names the folder, keeps its address.
version="$(cd "$out/files" && find . -type f -print0 | LC_ALL=C sort -z |
  xargs -0 cat | shasum | cut -c1-12)"
mv "$out/files" "$out/$version"

# Flutter's own script starts the app full screen; this starts it in the
# page's host element instead, and takes away the loading animation once the
# studio shows.
sed '/^_flutter.loader.load(/,$d' build/web/flutter_bootstrap.js >"$out/studio_boot.js"

# The sizes of the engine and app files the loader downloads, so the loader's
# bar can show how much of them has arrived: the engine files, and the assets
# (fonts, presets, images), leaving out those it never fetches as it starts
# (the licenses, shaders, the reference text). Each is the size on disk, which is also the size
# the browser reads them at, whatever the transfer encoding.
sizes="$(cd "$out/$version" && { printf '%s\n' main.dart.wasm canvaskit/skwasm.wasm \
  canvaskit/skwasm_heavy.wasm main.dart.js canvaskit/canvaskit.wasm; \
  find assets -type f ! -name NOTICES ! -name '*.frag' ! -name '*.md' \
    ! -name AssetManifest.bin | sort; } | while read -r f; do
  printf '"%s":%s,' "$f" "$(wc -c <"$f" | tr -d ' ')"
done)"
printf 'const studioSizes = {%s};\n' "${sizes%,}" >>"$out/studio_boot.js"
printf 'const studioBase = "/studio_app/%s/";\n' "$version" >>"$out/studio_boot.js"

cat >>"$out/studio_boot.js" <<'JS'

// Flutter's loader doesn't report progress, so this counts the bytes of the
// engine and app files as they arrive. It watches the same downloads the
// loader makes: those files are fetched through `fetch`, and the bar shows how
// much of them is in.
(() => {
  // The engine the loader picks, worked out the way its bootstrap does.
  const blink =
    typeof ImageDecoder !== "undefined" &&
    (navigator.vendor === "Google Inc." || navigator.userAgent.includes("Edg/"));
  const breakIterators =
    typeof Intl.v8BreakIterator !== "undefined" && typeof Intl.Segmenter !== "undefined";
  const heavy = !blink || !breakIterators;
  const files = _flutter.supportsDart2Wasm
    ? ["main.dart.wasm", heavy ? "canvaskit/skwasm_heavy.wasm" : "canvaskit/skwasm.wasm"]
    : ["canvaskit/canvaskit.wasm"];
  // The assets are counted with the engine, since the studio isn't ready until
  // they have loaded too.
  const assets = Object.keys(studioSizes).filter((file) => file.startsWith("assets/"));
  const counted = [...files, ...assets];
  const total = counted.reduce((sum, file) => sum + studioSizes[file], 0);
  const received = {};

  const show = () => {
    const done = Object.values(received).reduce((sum, n) => sum + n, 0);
    const fill = document.querySelector("#studio-loader .studio-loader-fill");
    fill?.style.setProperty("width", Math.min(100, (done / total) * 100) + "%");
  };

  const fetchFile = window.fetch.bind(window);
  window.fetch = (input, init) => {
    const url = new URL(typeof input === "string" ? input : input.url, location.href);
    const name = url.pathname.startsWith(studioBase)
      ? url.pathname.slice(studioBase.length)
      : null;
    const response = fetchFile(input, init);
    if (!counted.includes(name)) return response;
    return response.then((res) => {
      if (!res.body) return res;
      const reader = res.body.getReader();
      const stream = new ReadableStream({
        async pull(controller) {
          const { done, value } = await reader.read();
          if (done) {
            controller.close();
            return;
          }
          received[name] = (received[name] ?? 0) + value.byteLength;
          show();
          controller.enqueue(value);
        },
        cancel(reason) {
          return reader.cancel(reason);
        },
      });
      return new Response(stream, {
        status: res.status,
        statusText: res.statusText,
        headers: res.headers,
      });
    });
  };
})();

_flutter.loader.load({
  config: {
    entrypointBaseUrl: studioBase,
    canvasKitBaseUrl: studioBase + "canvaskit/",
  },
  onEntrypointLoaded: async (engineInitializer) => {
    const app = await engineInitializer.initializeEngine({
      hostElement: document.getElementById("studio-host"),
      assetBase: studioBase,
      canvasKitBaseUrl: studioBase + "canvaskit/",
    });
    // The studio gives the host its height once it has loaded its files and
    // laid itself out, so the loader stays until then.
    const host = document.getElementById("studio-host");
    new MutationObserver((_, observer) => {
      if (!host.style.height) return;
      observer.disconnect();
      document.getElementById("studio-loader")?.remove();
    }).observe(host, { attributes: true, attributeFilter: ["style"] });
    await app.runApp();
  },
});
JS

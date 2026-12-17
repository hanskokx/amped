import "dart:convert";
import "dart:io";

import "package:code_assets/code_assets.dart";
import "package:crypto/crypto.dart";
import "package:hooks/hooks.dart";
import "package:native_toolchain_c/native_toolchain_c.dart";

/// Compiles the skin renderer in the app's `native/skin_preview`, the one its
/// Quick Look, Explorer and freedesktop previews use. stb_image.h is not
/// committed: the hook fetches it as `stb_image.json` pins it, the way the
/// fallback fonts are fetched.
Future<void> main(List<String> args) async {
  await build(args, (input, output) async {
    if (!input.config.buildCodeAssets) return;
    final native = input.packageRoot.resolve("../../../native/skin_preview/");
    await _fetchStbImage(native, output);
    await CBuilder.library(
      name: "skin_preview",
      assetName: "src/bindings.dart",
      sources: [native.resolve("skin_preview.c").toFilePath()],
      includes: [native.toFilePath()],
      flags: ["-O2"],
    ).run(input: input, output: output);
  });
}

/// Writes `native/skin_preview/stb_image.h` as the `stb_image.json` beside it
/// pins it, checked against its SHA-256, so every build compiles the pinned
/// upstream file and a clean checkout fetches it once. The pin is a build
/// dependency, so moving it to a new version rebuilds.
Future<void> _fetchStbImage(Uri nativeDir, BuildOutputBuilder output) async {
  final pinUri = nativeDir.resolve("stb_image.json");
  output.dependencies.add(pinUri);
  final pin =
      jsonDecode(File.fromUri(pinUri).readAsStringSync())
          as Map<String, Object?>;
  final url = pin["url"]! as String;
  final pinnedSha = pin["sha256"]! as String;
  final header = File.fromUri(nativeDir.resolve("stb_image.h"));
  if (header.existsSync() &&
      sha256.convert(header.readAsBytesSync()).toString() == pinnedSha) {
    return;
  }
  final List<int> bytes;
  try {
    bytes = await _download(url);
  } on Object catch (error) {
    throw StateError(
      "Could not download stb_image.h from $url: $error\n"
      "The build hook fetches stb_image.h as "
      "native/skin_preview/stb_image.json pins it; run the build again "
      "with a connection.",
    );
  }
  final actual = sha256.convert(bytes).toString();
  if (actual != pinnedSha) {
    throw StateError(
      "stb_image.h from $url is not the pinned file "
      "(expected $pinnedSha, got $actual). If upstream moved it on "
      "purpose, point native/skin_preview/stb_image.json at the new "
      "file and hash.",
    );
  }
  header.writeAsBytesSync(bytes);
}

/// Downloads [url] (following redirects) and returns its bytes.
Future<List<int>> _download(String url) async {
  final client = HttpClient();
  try {
    final request = await client.getUrl(Uri.parse(url));
    final response = await request.close();
    if (response.statusCode != 200) {
      await response.drain<void>();
      throw HttpException("HTTP ${response.statusCode}", uri: Uri.parse(url));
    }
    final bytes = <int>[];
    await for (final chunk in response) {
      bytes.addAll(chunk);
    }
    return bytes;
  } finally {
    client.close();
  }
}

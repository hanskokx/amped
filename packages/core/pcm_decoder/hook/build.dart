import "dart:convert";
import "dart:io";

import "package:code_assets/code_assets.dart";
import "package:crypto/crypto.dart";
import "package:hooks/hooks.dart";
import "package:native_toolchain_c/native_toolchain_c.dart";

/// Compiles the decoder with miniaudio, hiding miniaudio's own symbols so
/// they can't clash with the copy inside flutter_soloud. miniaudio.h is not
/// committed: the hook fetches it as `miniaudio.json` pins it, the way the
/// fallback fonts are fetched.
Future<void> main(List<String> args) async {
  await build(args, (input, output) async {
    if (!input.config.buildCodeAssets) return;
    await _fetchMiniaudio(input.packageRoot, output);
    final windows = input.config.code.targetOS == OS.windows;
    await CBuilder.library(
      name: "pcm_decoder",
      assetName: "pcm_decoder.dart",
      sources: ["src/pcm_decoder.c"],
      includes: ["src"],
      flags: windows ? const [] : const ["-fvisibility=hidden"],
      libraries: windows ? const [] : const ["m"],
      optimizationLevel: OptimizationLevel.o2,
    ).run(input: input, output: output);
  });
}

/// Writes `src/third_party/miniaudio.h` as `hook/miniaudio.json` pins it,
/// checked against its SHA-256, so every build compiles the pinned upstream
/// file and a clean checkout fetches it once. The pin is a build dependency,
/// so moving it to a new version rebuilds.
Future<void> _fetchMiniaudio(
  Uri packageRoot,
  BuildOutputBuilder output,
) async {
  final pinUri = packageRoot.resolve("hook/miniaudio.json");
  output.dependencies.add(pinUri);
  final pin =
      jsonDecode(File.fromUri(pinUri).readAsStringSync())
          as Map<String, Object?>;
  final url = pin["url"]! as String;
  final pinnedSha = pin["sha256"]! as String;
  final header = File.fromUri(
    packageRoot.resolve("src/third_party/miniaudio.h"),
  );
  if (header.existsSync() &&
      sha256.convert(header.readAsBytesSync()).toString() == pinnedSha) {
    return;
  }
  final List<int> bytes;
  try {
    bytes = await _download(url);
  } on Object catch (error) {
    throw StateError(
      "Could not download miniaudio.h from $url: $error\n"
      "The build hook fetches miniaudio.h as hook/miniaudio.json pins "
      "it; run the build again with a connection.",
    );
  }
  final actual = sha256.convert(bytes).toString();
  if (actual != pinnedSha) {
    throw StateError(
      "miniaudio.h from $url is not the pinned file "
      "(expected $pinnedSha, got $actual). If upstream moved it on "
      "purpose, point hook/miniaudio.json at the new file and hash.",
    );
  }
  header.parent.createSync(recursive: true);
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

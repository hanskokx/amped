import "dart:io";

import "package:build/build.dart";

import "src/fetch.dart";
import "src/manifest.dart";

export "src/fetch.dart";
export "src/manifest.dart";

/// The builder; [cache] is where downloads are kept (a test's own folder).
Builder fallbackFonts(
  BuilderOptions options, {
  Directory? cache,
  String? Function(String url) mirror = jsDelivrMirror,
}) => _FallbackFonts(cache ?? _defaultCache, mirror);

/// Where downloads are kept between builds, so a clean checkout downloads once
/// and a font is never downloaded twice for the same pin.
Directory get _defaultCache => Directory(".dart_tool/amped_fallback_fonts");

/// Writes `lib/fonts/*` of the fallback fonts package from its manifest,
/// `lib/fonts.json`: each file as the manifest pins it, checked against its
/// SHA-256. The files are not committed.
class _FallbackFonts implements Builder {
  const _FallbackFonts(this._cache, this._mirror);

  final Directory _cache;

  /// The second address of a file, tried when the pinned one does not answer:
  /// GitHub refuses downloads for a while when too many come from one place.
  final String? Function(String url) _mirror;

  @override
  Map<String, List<String>> get buildExtensions => {
    "fonts.json": _outputs,
  };

  @override
  Future<void> build(BuildStep buildStep) async {
    final manifest = FontManifest.parse(
      await buildStep.readAsString(buildStep.inputId),
    );
    for (final file in manifest.files) {
      final output = AssetId(
        buildStep.inputId.package,
        "lib/fonts/${file.file}",
      );
      await buildStep.writeAsBytes(output, await _bytes(file));
    }
  }

  Future<List<int>> _bytes(FontFile file) async {
    final cached = File("${_cache.path}/${file.sha256}");
    if (cached.existsSync()) {
      final bytes = cached.readAsBytesSync();
      if (sha256Of(bytes) == file.sha256) return bytes;
    }
    final List<int> bytes;
    try {
      bytes = await _download(file.url);
    } on Object catch (error) {
      throw StateError(
        "Could not download ${file.file} from ${file.url}: $error\n"
        "The fallback fonts are fetched when code is generated; run "
        "`dart run build_runner build --workspace` with a connection.",
      );
    }
    final actual = sha256Of(bytes);
    if (actual != file.sha256) {
      throw StateError(
        "${file.file} from ${file.url} is not the pinned file "
        "(expected ${file.sha256}, got $actual). If upstream moved it on "
        "purpose, run `dart run tool/dev/update_emoji_font.dart --all`.",
      );
    }
    _cache.createSync(recursive: true);
    cached.writeAsBytesSync(bytes);
    return bytes;
  }

  Future<List<int>> _download(String url) async {
    try {
      return await download(url);
    } on Object {
      final mirrored = _mirror(url);
      if (mirrored == null) rethrow;
      return download(mirrored);
    }
  }
}

/// Every file the manifest can name, for [buildExtensions]; build_runner needs
/// the outputs before it reads the manifest. `fonts_test.dart` checks that
/// this is exactly the manifest's list.
const List<String> _outputs = [
  "fonts/NotoEmoji-OFL.txt",
  "fonts/NotoEmoji.ttf",
  "fonts/NotoSans-OFL.txt",
  "fonts/NotoSansArabic.ttf",
  "fonts/NotoSansArmenian.ttf",
  "fonts/NotoSansBengali.ttf",
  "fonts/NotoSansDevanagari.ttf",
  "fonts/NotoSansEthiopic.ttf",
  "fonts/NotoSansGeorgian.ttf",
  "fonts/NotoSansGothic.ttf",
  "fonts/NotoSansGujarati.ttf",
  "fonts/NotoSansGurmukhi.ttf",
  "fonts/NotoSansHebrew.ttf",
  "fonts/NotoSansKannada.ttf",
  "fonts/NotoSansKhmer.ttf",
  "fonts/NotoSansLao.ttf",
  "fonts/NotoSansMalayalam.ttf",
  "fonts/NotoSansMyanmar.ttf",
  "fonts/NotoSansOgham.ttf",
  "fonts/NotoSansRunic.ttf",
  "fonts/NotoSansSinhala.ttf",
  "fonts/NotoSansSymbols.ttf",
  "fonts/NotoSansSymbols2.ttf",
  "fonts/NotoSansTamil.ttf",
  "fonts/NotoSansTelugu.ttf",
  "fonts/NotoSansThai.ttf",
];

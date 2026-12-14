import "dart:io";

import "package:amped_font_builder/builder.dart";
import "package:test/test.dart";

const String _fonts = "../amped_fallback_fonts";

void main() {
  late FontManifest manifest;
  setUp(() {
    manifest = FontManifest.parse(
      File("$_fonts/lib/fonts.json").readAsStringSync(),
    );
  });

  test("every file is pinned to a commit and a checksum", () {
    for (final file in manifest.files) {
      expect(
        file.sha256,
        matches(RegExp(r"^[0-9a-f]{64}$")),
        reason: file.file,
      );
      expect(file.url, startsWith("https://raw.githubusercontent.com/"));
      expect(file.url, matches(RegExp(r"/[0-9a-f]{40}/")), reason: file.file);
    }
  });

  test("build.yaml lists the manifest's files", () {
    final yaml = File("build.yaml").readAsStringSync();
    final listed = RegExp(
      r'- "fonts/([^"]+)"',
    ).allMatches(yaml).map((m) => m[1]!).toSet();
    expect(listed, {for (final f in manifest.files) f.file});
  });

  test("the builder's outputs are the manifest's files", () {
    final source = File("lib/builder.dart").readAsStringSync();
    final listed = RegExp(
      r'"fonts/([^"]+)"',
    ).allMatches(source).map((m) => m[1]!).toSet();
    expect(listed, {for (final f in manifest.files) f.file});
  });

  test("the package's pubspec registers every family", () {
    final pubspec = File("$_fonts/pubspec.yaml").readAsStringSync();
    final dart = File(
      "$_fonts/lib/amped_fallback_fonts.dart",
    ).readAsStringSync();
    for (final file in manifest.files.where((f) => f.family != null)) {
      expect(pubspec, contains("family: ${file.family}\n"), reason: file.file);
      expect(pubspec, contains("asset: lib/fonts/${file.file}\n"));
      expect(dart, contains('"packages/amped_fallback_fonts/${file.family}"'));
    }
  });

  test("the manifest round-trips", () {
    expect(FontManifest.parse(manifest.encode()).encode(), manifest.encode());
  });
}

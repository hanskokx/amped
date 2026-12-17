import "dart:convert";

/// One file the fallback fonts package bundles: a font, or the license that
/// comes with it.
class FontFile {
  const FontFile({
    required this.file,
    required this.url,
    required this.sha256,
    this.family,
  });

  factory FontFile.fromJson(Map<String, Object?> json) => FontFile(
    file: json["file"]! as String,
    url: json["url"]! as String,
    sha256: json["sha256"]! as String,
    family: json["family"] as String?,
  );

  /// The file's name in `lib/fonts/`.
  final String file;

  /// Where it comes from, pinned to a commit so a build gives the same bytes.
  final String url;

  /// The SHA-256 of the file, in lowercase hexadecimal.
  final String sha256;

  /// The font family the file is registered as; null for a license.
  final String? family;

  FontFile copyWith({String? url, String? sha256}) => FontFile(
    file: file,
    url: url ?? this.url,
    sha256: sha256 ?? this.sha256,
    family: family,
  );

  Map<String, Object?> toJson() => {
    "file": file,
    if (family != null) "family": family,
    "url": url,
    "sha256": sha256,
  };
}

/// `lib/fonts.json` of the fallback fonts package.
class FontManifest {
  const FontManifest(this.files);

  factory FontManifest.parse(String source) {
    final json = jsonDecode(source) as Map<String, Object?>;
    return FontManifest([
      for (final f in json["files"]! as List<Object?>)
        FontFile.fromJson(f! as Map<String, Object?>),
    ]);
  }

  final List<FontFile> files;

  String encode() {
    const encoder = JsonEncoder.withIndent("  ");
    return "${encoder.convert({
      "files": [for (final f in files) f.toJson()],
    })}\n";
  }
}

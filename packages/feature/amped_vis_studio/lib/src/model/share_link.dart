import "dart:convert";

import "package:amped_preset/amped_preset.dart";

/// A preset as a link carries it.
class SharedPreset {
  const SharedPreset({required this.source, this.file, this.values = const {}});

  final String source;

  /// What its file is called, where it was given a name.
  final String? file;

  /// The settings its sender changed, by control ID, and the title's switch.
  final Map<String, int> values;
}

/// A preset packed into the fragment of a link, the part after `#`, which a
/// browser doesn't send to the server: `p=` and then, as base64url, the
/// gzipped JSON of it.
abstract final class ShareLink {
  static const String _prefix = "p=";
  static const int _version = 1;

  /// The longest fragment that is read.
  static const int _maxLength = 256 * 1024;

  /// The most a fragment may unpack to: a preset of the largest size, with
  /// the room that writing it as JSON can add.
  static const int _maxUnpacked = 6 * Preset.maxBytes + 4096;

  /// The fragment for [preset], gzipped by [compress].
  static Future<String> fragment(
    SharedPreset preset,
    Future<List<int>> Function(List<int> bytes) compress,
  ) async {
    final json = jsonEncode({
      "v": _version,
      "s": preset.source,
      if (preset.file != null) "n": preset.file,
      if (preset.values.isNotEmpty) "c": preset.values,
    });
    final bytes = await compress(utf8.encode(json));
    return "$_prefix${base64Url.encode(bytes).replaceAll("=", "")}";
  }

  /// The preset in [fragment], unpacked by [decompress], or null when the
  /// fragment isn't a shared preset's. Throws a [FormatException] when it is
  /// one that can't be read.
  static Future<SharedPreset?> read(
    String fragment,
    Stream<List<int>> Function(List<int> bytes) decompress,
  ) async {
    if (!fragment.startsWith(_prefix)) return null;
    if (fragment.length > _maxLength) {
      throw const FormatException("The link is too long.");
    }
    final packed = base64Url.decode(
      base64Url.normalize(fragment.substring(_prefix.length)),
    );
    final unpacked = <int>[];
    try {
      await for (final chunk in decompress(packed)) {
        unpacked.addAll(chunk);
        // Stopping here stops the unpacking.
        if (unpacked.length > _maxUnpacked) break;
      }
    } on Object {
      throw const FormatException("The link can't be unpacked.");
    }
    if (unpacked.length > _maxUnpacked) {
      throw const FormatException("The preset is too large.");
    }
    return _preset(jsonDecode(utf8.decode(unpacked)));
  }

  static SharedPreset _preset(Object? json) {
    if (json case {"v": _version, "s": final String source}) {
      final file = json["n"];
      final values = json["c"] ?? const <String, Object?>{};
      if (utf8.encode(source).length <= Preset.maxBytes &&
          (file == null || file is String) &&
          values is Map<String, Object?> &&
          values.values.every((value) => value is int)) {
        return SharedPreset(
          source: source,
          file: file as String?,
          values: values.cast<String, int>(),
        );
      }
    }
    throw const FormatException("The link holds no preset.");
  }
}

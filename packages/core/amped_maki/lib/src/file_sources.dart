import "dart:convert";
import "dart:io";

import "source_provider.dart";

/// Sources read from the file system. Only where `dart:io` exists.
class MakiFileSources implements MakiSourceProvider {
  const MakiFileSources();

  @override
  String? read(String path) {
    final file = File(path);
    if (!file.existsSync()) return null;
    final bytes = file.readAsBytesSync();
    // UTF-8, or else Windows-1252-ish (Latin-1), which old skins' sources
    // are in.
    try {
      return utf8.decode(bytes);
    } on FormatException {
      return latin1.decode(bytes);
    }
  }

  @override
  String parent(String path) => File(path).parent.path;

  @override
  String join(String folder, String name) => "$folder/$name";

  @override
  String key(String path) => File(path).absolute.path;

  @override
  List<String> enclosingBases(String includer, String name) {
    final segments = name.replaceAll("\\", "/").split("/");
    if (segments.length < 2 ||
        segments.first == "." ||
        segments.first == "..") {
      return const [];
    }
    final first = segments.first.toLowerCase();
    final bases = <String>[];
    var folder = File(includer).absolute.parent;
    while (true) {
      final names = folder.uri.pathSegments.where((e) => e.isNotEmpty);
      if (names.isNotEmpty && names.last.toLowerCase() == first) {
        bases.add(folder.parent.path);
      }
      final up = folder.parent;
      if (up.path == folder.path) break;
      folder = up;
    }
    return bases;
  }

  /// The folders of the `MAKI_INCLUDE` environment variable (separated like
  /// `PATH`), where headers that replace the built-in ones can be kept.
  @override
  List<String> get fallbackDirectories => [
    ...?Platform.environment["MAKI_INCLUDE"]?.split(
      Platform.isWindows ? ";" : ":",
    ),
  ].where((d) => d.isNotEmpty).toList();
}

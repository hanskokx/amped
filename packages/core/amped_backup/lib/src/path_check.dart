import "dart:io";

import "report.dart";

final RegExp _scheme = RegExp("^[A-Za-z][A-Za-z0-9+.-]+:");
final RegExp _absolute = RegExp(r"^(/|\\\\|[A-Za-z]:[/\\])");

/// The local files and folders among [locations] that aren't there, counted
/// by the folder they should be in. Web and server addresses aren't checked.
List<MissingFolder> findMissingPaths(
  Iterable<String> locations, {
  bool Function(String path)? exists,
}) {
  final there = exists ?? _exists;
  final counts = <String, int>{};
  for (final location in locations.toSet()) {
    final path = _localPath(location);
    if (path == null || there(path)) continue;
    final end = path.lastIndexOf(RegExp(r"[/\\]"));
    final folder = end <= 0 ? "/" : path.substring(0, end);
    counts.update(folder, (count) => count + 1, ifAbsent: () => 1);
  }
  return [
    for (final folder in counts.keys.toList()..sort())
      (folder: folder, count: counts[folder]!),
  ];
}

String? _localPath(String location) {
  if (location.startsWith("file://")) {
    try {
      return Uri.parse(location).toFilePath();
    } on Object {
      return null;
    }
  }
  if (_scheme.hasMatch(location)) return null;
  return _absolute.hasMatch(location) ? location : null;
}

bool _exists(String path) =>
    FileSystemEntity.typeSync(path) != FileSystemEntityType.notFound;

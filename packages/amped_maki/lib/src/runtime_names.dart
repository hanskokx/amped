import "dart:io";

/// The identifiers written as string literals in the `.dart` files of
/// [directory] and its folders, lower-cased and sorted. `builtin_scripts.dart`
/// is left out: its strings are encoded compiled scripts, not names.
List<String> runtimeNames(Directory directory) {
  final literal = RegExp(r'"([A-Za-z_][A-Za-z0-9_]*)"');
  final names = <String>{};
  for (final file in directory.listSync(recursive: true).whereType<File>()) {
    if (!file.path.endsWith(".dart") ||
        file.uri.pathSegments.last == "builtin_scripts.dart") {
      continue;
    }
    for (final m in literal.allMatches(file.readAsStringSync())) {
      names.add(m[1]!.toLowerCase());
    }
  }
  return names.toList()..sort();
}

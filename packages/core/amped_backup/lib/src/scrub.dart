import "dart:convert";

import "package:amped_library/amped_library.dart";

import "portable_paths.dart";

/// [value] as it goes into a backup: no credentials in any address, and paths
/// in Amped's folder relative to it. JSON text is cleaned string by string.
String scrubText(String value, PortablePaths paths) => _mapText(
  value,
  (text) => paths.pack(_withoutCredentials(text)),
);

/// [text] without the credentials of an address it is, or has inside it. A
/// text with no address is left as written.
String _withoutCredentials(String text) =>
    text.contains("://") ? textWithoutSecrets(withoutSecrets(text)) : text;

/// [value] from a backup, its paths in this machine's folder.
String restoreText(String value, PortablePaths paths) =>
    _mapText(value, paths.unpack);

String _mapText(String value, String Function(String) change) {
  if (value.startsWith("[") || value.startsWith("{")) {
    try {
      final decoded = jsonDecode(value);
      final mapped = jsonEncode(mapStrings(decoded, change));
      // Keep the text as it was saved unless something in it changed.
      return mapped == jsonEncode(decoded) ? value : mapped;
    } on FormatException {
      // Not JSON after all.
    }
  }
  return change(value);
}

/// [value], a decoded JSON document, with [change] made to each string in it.
Object? mapStrings(Object? value, String Function(String) change) =>
    switch (value) {
      final String text => change(text),
      final List<Object?> list => [
        for (final item in list) mapStrings(item, change),
      ],
      final Map<Object?, Object?> map => <String, Object?>{
        for (final MapEntry(:key, :value) in map.entries)
          "$key": mapStrings(value, change),
      },
      _ => value,
    };

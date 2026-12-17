import "dart:convert";
import "dart:io";

import "package:flutter_test/flutter_test.dart";

void main() {
  test("every template string has a description", () {
    final file = File("lib/l10n/app_en.arb");
    final arb = jsonDecode(file.readAsStringSync()) as Map<String, dynamic>;

    final missing = <String>[
      for (final key in arb.keys)
        if (!key.startsWith("@"))
          if (!_hasDescription(arb["@$key"])) key,
    ];

    expect(
      missing,
      isEmpty,
      reason: 'Add an "@key" entry with a "description" for: $missing',
    );
  });
}

bool _hasDescription(Object? meta) {
  if (meta is! Map) return false;
  final description = meta["description"];
  return description is String && description.trim().isNotEmpty;
}

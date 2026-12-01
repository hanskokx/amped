import "dart:io";

import "package:flutter_test/flutter_test.dart";

const _computers = {"macos", "windows", "linux"};
const _phones = {"android", "ios"};
const _known = {"all", "mobile", "desktop", "web", ..._computers, ..._phones};

void main() {
  /// The first line of each entry, without its dash.
  final entries = [
    for (final line in File("CHANGELOG.md").readAsLinesSync())
      if (line.startsWith("- ")) line.substring(2),
  ];

  test("every changelog entry starts with its platforms' tags", () {
    expect(entries, isNotEmpty);
    for (final entry in entries) {
      final leading = RegExp(r"^(\[[a-z]+\] )+").stringMatch(entry);
      expect(leading, isNotNull, reason: "no tag: $entry");
      final tags = [
        for (final match in RegExp("[a-z]+").allMatches(leading!)) match[0]!,
      ];
      expect(_known.containsAll(tags), isTrue, reason: "unknown tag: $entry");
      expect(tags.toSet(), hasLength(tags.length), reason: "twice: $entry");
    }
  });

  test("changelog tags are the fewest that say it", () {
    for (final entry in entries) {
      final tags = {
        for (final match in RegExp(r"\[([a-z]+)\] ").allMatches(
          RegExp(r"^(\[[a-z]+\] )*").stringMatch(entry)!,
        ))
          match[1]!,
      };
      if (tags.contains("all")) {
        expect(tags.difference({"all", "web"}), isEmpty, reason: entry);
      }
      expect(tags.containsAll(_computers), isFalse, reason: entry);
      expect(tags.containsAll(_phones), isFalse, reason: entry);
      expect(tags.containsAll({"mobile", "desktop"}), isFalse, reason: entry);
      if (tags.contains("mobile")) {
        expect(tags.intersection(_phones), isEmpty, reason: entry);
      }
      if (tags.contains("desktop")) {
        expect(tags.intersection(_computers), isEmpty, reason: entry);
      }
    }
  });
}

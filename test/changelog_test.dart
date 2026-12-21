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

  test("the Unreleased section groups entries by platform, in order", () {
    final lines = File("CHANGELOG.md").readAsLinesSync();
    final start = lines.indexOf("## Unreleased");
    if (start == -1) return; // No entries yet since the last release.
    var end = lines.length;
    for (var i = start + 1; i < lines.length; i++) {
      if (lines[i].startsWith("## ")) {
        end = i;
        break;
      }
    }
    final groups = <String>[];
    final perGroup = <String, int>{};
    var group = "";
    for (final line in lines.sublist(start + 1, end)) {
      if (line.startsWith("### ")) {
        final tags = [
          for (final match in RegExp(r"\[([a-z]+)\]").allMatches(line))
            match[1]!,
        ];
        expect(
          tags,
          hasLength(1),
          reason: "heading with more than one tag: $line",
        );
        expect(
          _known.contains(tags.single),
          isTrue,
          reason: "unknown tag: $line",
        );
        group = tags.single;
        groups.add(group);
        // Registered here, so a heading with no entry under it stays at
        // zero and fails the check below.
        perGroup[group] ??= 0;
      } else if (line.startsWith("- ")) {
        final entry = line.substring(2);
        final leading = RegExp(r"^(\[[a-z]+\] )+").stringMatch(entry);
        expect(leading, isNotNull, reason: "no tag: $line");
        final first = RegExp(r"\[([a-z]+)\]").firstMatch(leading!)!.group(1)!;
        expect(first, equals(group), reason: "entry outside its group: $line");
        perGroup[group] = (perGroup[group] ?? 0) + 1;
      }
    }
    expect(groups, isNotEmpty);
    expect(
      groups,
      equals((List.of(groups))..sort()),
      reason: "groups out of order",
    );
    for (final entry in perGroup.entries) {
      expect(entry.value, isPositive, reason: "group [${entry.key}] is empty");
    }
  });

  test("changelog tags are the fewest that say it", () {
    for (final entry in entries) {
      final tags = {
        for (final match in RegExp(
          r"\[([a-z]+)\] ",
        ).allMatches(RegExp(r"^(\[[a-z]+\] )*").stringMatch(entry)!))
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

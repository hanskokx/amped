// Fails when CHANGELOG.md breaks the rules written at its top and in
// CONTRIBUTING.md.
//
// Run from the repository root:
//
//     dart tool/ci/check_changelog.dart
//
// It imports only `dart:io`, so it runs as a plain script, without resolving
// the workspace: CI runs it on every pull request, one that only edits the
// changelog included.
//
// It reports:
//
// * an entry with no platform tag, an unknown or repeated one, or tags that a
//   single one could replace;
// * a section out of place (Future, Unreleased, then the versions, newest
//   first) or a repeated one;
// * a section whose platform groups are repeated or out of alphabetical order;
// * under Unreleased, an entry outside its first tag's group, a heading that
//   is not one known tag, or an empty group.
import "dart:io";

const _computers = {"macos", "windows", "linux"};
const _phones = {"android", "ios"};
const _known = {"all", "mobile", "desktop", "web", ..._computers, ..._phones};

final _leadingTags = RegExp(r"^(\[[a-z]+\] )+");
final _tag = RegExp(r"\[([a-z]+)\]");

void main() {
  final problems = changelogProblems(File("CHANGELOG.md").readAsLinesSync());
  if (problems.isEmpty) {
    stdout.writeln("CHANGELOG.md is in order.");
    return;
  }
  problems.forEach(stderr.writeln);
  exitCode = 1;
}

/// What is wrong with a changelog of these [lines], one message each.
List<String> changelogProblems(List<String> lines) => [
  ..._entryProblems(lines),
  ..._sectionProblems(lines),
  ..._groupProblems(lines),
  ..._unreleasedProblems(lines),
];

List<String> _tagsOf(String text) => [
  for (final match in _tag.allMatches(text)) match[1]!,
];

/// The tags an entry's first line starts with.
List<String> _entryTags(String line) =>
    _tagsOf(_leadingTags.stringMatch(line.substring(2)) ?? "");

List<String> _entryProblems(List<String> lines) {
  final entries = lines.where((line) => line.startsWith("- ")).toList();
  if (entries.isEmpty) return ["The changelog has no entries."];
  final problems = <String>[];
  for (final line in entries) {
    final list = _entryTags(line);
    final tags = list.toSet();
    if (tags.isEmpty) {
      problems.add("No platform tag: $line");
      continue;
    }
    if (!_known.containsAll(tags)) problems.add("Unknown tag: $line");
    if (tags.length != list.length) problems.add("Tag given twice: $line");
    final replaceable =
        tags.contains("all") && tags.difference({"all", "web"}).isNotEmpty ||
        tags.containsAll(_computers) ||
        tags.containsAll(_phones) ||
        tags.containsAll({"mobile", "desktop"}) ||
        tags.contains("mobile") && tags.intersection(_phones).isNotEmpty ||
        tags.contains("desktop") && tags.intersection(_computers).isNotEmpty;
    if (replaceable) problems.add("Fewer tags say the same: $line");
  }
  return problems;
}

List<String> _sectionProblems(List<String> lines) {
  final titles = [
    for (final line in lines)
      if (line.startsWith("## ")) line.substring(3),
  ];
  final problems = <String>[];
  final seen = <String>{};
  // Where the last section belongs: Future, Unreleased, then the versions.
  var rank = 0;
  List<int>? newer;
  for (final title in titles) {
    if (!seen.add(title)) {
      problems.add("Section given twice: $title");
      continue;
    }
    final version = RegExp(r"^\d+\.\d+\.\d+$").hasMatch(title)
        ? [for (final part in title.split(".")) int.parse(part)]
        : null;
    final place = switch (title) {
      "Future" => 0,
      "Unreleased" => 1,
      _ => 2,
    };
    if (place == 2 && version == null) {
      problems.add("Not a version: $title");
      continue;
    }
    if (place < rank ||
        version != null && newer != null && !_isNewer(newer, version)) {
      problems.add("Section out of order: $title");
    }
    rank = place;
    newer = version ?? newer;
  }
  return problems;
}

bool _isNewer(List<int> a, List<int> b) {
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return a[i] > b[i];
  }
  return false;
}

List<String> _groupProblems(List<String> lines) {
  var section = "";
  final groups = <String, List<String>>{};
  for (final line in lines) {
    if (line.startsWith("## ")) section = line.substring(3);
    if (line.startsWith("### ")) {
      (groups[section] ??= []).add(line.substring(4));
    }
  }
  return [
    for (final MapEntry(:key, :value) in groups.entries)
      if (value.join("\n") != (value.toSet().toList()..sort()).join("\n"))
        "Groups of $key repeated or out of order: ${value.join(" ")}",
  ];
}

List<String> _unreleasedProblems(List<String> lines) {
  final start = lines.indexOf("## Unreleased");
  if (start == -1) return []; // No entries yet since the last release.
  final problems = <String>[];
  final entriesIn = <String, int>{};
  String? group;
  for (final line in lines.skip(start + 1)) {
    if (line.startsWith("## ")) break;
    if (line.startsWith("### ")) {
      final tags = _tagsOf(line);
      group = tags.length == 1 && _known.contains(tags.single)
          ? tags.single
          : null;
      if (group == null) {
        problems.add("Heading is not one known tag: $line");
      } else {
        entriesIn[group] ??= 0;
      }
    } else if (line.startsWith("- ")) {
      final tags = _entryTags(line);
      if (group == null || tags.isEmpty || tags.first != group) {
        problems.add("Entry outside its group: $line");
      } else {
        entriesIn[group] = entriesIn[group]! + 1;
      }
    }
  }
  if (entriesIn.isEmpty) problems.add("Unreleased has no groups.");
  for (final MapEntry(:key, :value) in entriesIn.entries) {
    if (value == 0) problems.add("Group [$key] is empty.");
  }
  return problems;
}

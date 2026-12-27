import "package:flutter_test/flutter_test.dart";

import "../../tool/ci/check_changelog.dart";

const _good = """
## Future

- [desktop] Behind a flag.

## Unreleased

### [all]

- [all] New.

### [ios]

- [ios] [web] Newer.

## 0.10.0

### [all]

- [all] Old.

## 0.9.1

- [all] Older.
""";

List<String> _problems(String from, String to) {
  expect(_good, contains(from));
  return changelogProblems(_good.replaceFirst(from, to).split("\n"));
}

void main() {
  test("accepts a changelog that follows the rules", () {
    expect(changelogProblems(_good.split("\n")), isEmpty);
  });

  for (final (name, from, to, problem) in const [
    ("an untagged entry", "[all] Old.", "Old.", "No platform tag"),
    ("an unknown tag", "[all] Old.", "[tv] Old.", "Unknown tag"),
    ("a repeated tag", "[all] Old.", "[all] [all] Old.", "Tag given twice"),
    ("needless tags", "[all] Old.", "[all] [ios] Old.", "Fewer tags"),
    ("a repeated version", "0.9.1", "0.10.0", "Section given twice"),
    ("an older version above", "0.10.0", "0.9.0", "out of order: 0.9.1"),
    ("Unreleased below a version", "## Future", "## 1.0.0", "out of order"),
    ("a stray heading", "0.9.1", "Soon", "Not a version"),
    ("groups out of order", "### [all]", "### [web]", "repeated or out of"),
    ("a repeated group", "### [ios]", "### [all]", "repeated or out of"),
    ("an entry outside its group", "- [all] New.", "- [web] New.", "outside"),
    ("an empty group", "- [all] New.", "", "Group [all] is empty"),
  ]) {
    test("reports $name", () {
      expect(_problems(from, to), contains(contains(problem)));
    });
  }
}

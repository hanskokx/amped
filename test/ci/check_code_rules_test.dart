// The first resolution reads the whole SDK, which a busy machine can take
// more than the default 30 seconds over.
@Timeout(Duration(minutes: 3))
library;

import "dart:io";

import "package:flutter_test/flutter_test.dart";

import "../../tool/ci/check_code_rules.dart";
import "code_rules_fixture.dart";

void main() {
  tearDownAll(disposeFixtures);

  group("file-length", () {
    String lines(int count) => "//\n" * count;

    test("500 lines are not found, with or without a last newline", () async {
      expect(await findingsIn(lines(500)), isEmpty);
      expect(await findingsIn("${lines(499)}//"), isEmpty);
    });

    test("501 lines are found, at the first line too many", () async {
      final found = await findingsIn(lines(501));
      expect(found.single.rule, "file-length");
      expect(found.single.line, 501);
      expect(found.single.path, "lib/fixture.dart");
      expect((await findingsIn("${lines(500)}//")).single.line, 501);
    });

    test("an allowance on the first line lets a data table through", () async {
      const allowance = "// code-rules: allowed (a table of glyphs)\n";
      expect(await findingsIn("$allowance${lines(501)}"), isEmpty);
      expect(
        (await findingsIn("\n$allowance${lines(501)}")).single.rule,
        "file-length",
      );
    });
  });

  group("the allowance comment", () {
    test("with a reason, lets what is below it through", () async {
      expect(
        await rulesInClass(
          "void a(String b) {\n"
          "  // code-rules: allowed (the text is Flutter's)\n"
          "  Arcane.log(b);\n}",
        ),
        isEmpty,
      );
    });

    test("without a reason, does not", () async {
      for (final comment in ["allowed", "allowed ()", "allowed ( )"]) {
        expect(
          await rulesInClass(
            "void a(String b) {\n  // code-rules: $comment\n"
            "  Arcane.log(b);\n}",
          ),
          ["constant-message"],
          reason: comment,
        );
      }
    });

    test("works above a declaration's comment and annotations", () async {
      expect(
        await rulesIn(
          "// code-rules: allowed (the platform calls it)\n"
          "/// Starts.\n@pragma(\n  'vm:entry-point',\n)\nvoid a() {}",
        ),
        isEmpty,
      );
    });

    test("does not reach past the next line of code", () async {
      expect(
        await rulesIn(
          "// code-rules: allowed (a reason)\nvoid a() {}\nvoid b() {}",
        ),
        ["top-level"],
      );
    });
  });

  group("the converted list", () {
    late Directory root;

    setUp(() {
      root = Directory.systemTemp.createTempSync("code_rules");
      for (final path in [
        "lib/src/app/a.dart",
        "packages/core/one/lib/a.dart",
        "packages/core/one/lib/a.mapper.dart",
        "packages/core/one/test/a_test.dart",
        "packages/core/one_more/lib/a.dart",
      ]) {
        File("${root.path}/$path").createSync(recursive: true);
      }
    });

    tearDown(() => root.deleteSync(recursive: true));

    test("a file outside it is not read", () {
      expect(convertedFiles(root, const {}), isEmpty);
      expect(
        convertedFiles(root, const {"packages/core/one"}).keys,
        ["packages/core/one/lib/a.dart"],
      );
    });

    test("a converted package's commands and build hooks are read", () {
      for (final path in ["bin/a.dart", "hook/build.dart", "tool/a.dart"]) {
        File("${root.path}/packages/core/one/$path").createSync(
          recursive: true,
        );
      }
      expect(
        convertedFiles(root, const {"packages/core/one"}).keys,
        [
          "packages/core/one/bin/a.dart",
          "packages/core/one/hook/build.dart",
          "packages/core/one/lib/a.dart",
        ],
      );
    });

    test("an entry may be a folder or a file", () {
      expect(
        convertedFiles(root, const {
          "lib/src/app",
          "packages/core/one_more/lib/a.dart",
        }).keys,
        ["lib/src/app/a.dart", "packages/core/one_more/lib/a.dart"],
      );
    });

    test("an entry that matches no file is stale", () {
      expect(
        staleEntries(
          const ["lib/src/app/a.dart"],
          const {"lib/src/app", "lib/src/gone"},
        ),
        ["lib/src/gone"],
      );
    });
  });

  test("every composition root is a file that is there", () {
    for (final path in compositionRoots) {
      expect(File(path).existsSync(), isTrue, reason: path);
    }
  });
}

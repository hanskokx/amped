import "dart:io";

import "package:amped_maki/amped_maki.dart";
import "package:test/test.dart";

const _script = """
#include <lib/std.mi>
Global Timer t;
Int Foo(Int a) { return a + missing; }
System.onScriptLoaded() {
  t = new Timer;
  undeclared = 3;
  t.setDelay(;
}
t.onTimer() {
  nothere();
  break;
}
""";

MakiCompilation _analyze(
  String source, [
  Map<String, String> more = const {},
]) => analyzeMaki(MakiMemorySources({"a.m": source, ...more}), "a.m");

void main() {
  group("analyzeMaki", () {
    test("a script without errors gives a binary and no diagnostics", () {
      final result = _analyze(
        "#include <lib/std.mi>\nGlobal Timer t;\n"
        "System.onScriptLoaded() { t = new Timer; t.setDelay(5); }\n",
      );
      expect(result.ok, isTrue);
      expect(result.binary, isNotEmpty);
      expect(result.errors, isEmpty);
    });

    test("the binary is the one compiling the file gives", () {
      const text =
          "#include <lib/std.mi>\nGlobal Timer t;\n"
          "System.onScriptLoaded() { t = new Timer; t.setDelay(5); }\n";
      final dir = Directory.systemTemp.createTempSync("maki_analyze");
      addTearDown(() => dir.deleteSync(recursive: true));
      final file = File("${dir.path}/a.m")..writeAsStringSync(text);
      expect(_analyze(text).binary, compileMaki(file.path));
    });

    test("every problem is reported, in order, with its place", () {
      final result = _analyze(_script);
      expect(result.ok, isFalse);
      expect(result.binary, isNull);
      final errors = result.errors.toList();
      expect(errors.map((e) => e.line), [3, 6, 7, 10, 11]);
      expect(errors.map((e) => e.message), [
        "missing is not declared",
        "undeclared is not declared",
        "missing ')'",
        "unknown function nothere",
        "break outside a loop",
      ]);
      // `missing` starts at column 29 of line 3 and is 7 characters long.
      expect(errors.first.column, 29);
      expect(errors.first.length, 7);
      expect(errors.first.path, "a.m");
    });

    test("the first error is the one compiling throws", () {
      expect(
        () => compileMakiSources(MakiMemorySources({"a.m": _script}), "a.m"),
        throwsA(
          isA<MakiCompileError>()
              .having(
                (e) => e.message,
                "message",
                "a.m:3: missing is not declared",
              )
              .having((e) => e.line, "line", 3),
        ),
      );
    });

    test("a block comment keeps the columns after it", () {
      final result = _analyze(
        "/* a comment */ System.onScriptLoaded() { nope = 1; }\n",
      );
      expect(result.errors.single.column, 43);
    });

    test("a missing include is reported on its line, and nothing else is", () {
      final result = _analyze('#include "nope.mi"\nInt x = y;\n');
      expect(result.errors.map((e) => (e.line, e.message)), [
        (1, "cannot find include nope.mi"),
      ]);
    });

    test("#error is a diagnostic", () {
      final result = _analyze("Global Int x;\n#error stop here\n");
      expect(result.errors.single.line, 2);
      expect(result.errors.single.message, "#error stop here");
    });

    test("an unclosed comment is reported where it opens", () {
      final result = _analyze("Global Int x;\n/* open\nGlobal Int y;\n");
      expect(result.errors.single.line, 2);
      expect(result.errors.single.message, "comment is never closed");
    });

    test("an unexpected character does not hide later errors", () {
      final result = _analyze("Global Int x;\n§\nGlobal Int y = z;\n");
      expect(result.errors.map((e) => e.line), [2, 3]);
    });

    test("a missing entry is an error", () {
      final result = analyzeMaki(MakiMemorySources({}), "gone.m");
      expect(result.ok, isFalse);
      expect(result.errors.single.message, contains("cannot read"));
    });

    test("members the runtime does not name are warnings", () {
      final result = _analyze(
        "#include <lib/std.mi>\nSystem.onScriptLoaded() { }\n"
        "System.onSetXuiParam(String a, String b) { }\n",
      );
      // Whatever it says, a warning never stops the binary.
      expect(result.ok, isTrue);
      expect(
        result.diagnostics.every((d) => d.severity == MakiSeverity.warning),
        isTrue,
      );
    });
  });

  group("MakiMemorySources", () {
    test("an include is found next to the includer", () {
      final result = analyzeMaki(
        MakiMemorySources({
          "skin/scripts/main.m":
              '#include "util.mi"\nSystem.onScriptLoaded() { helper(); }\n',
          "skin/scripts/util.mi": "Function helper();\nhelper() { }\n",
        }),
        "skin/scripts/main.m",
      );
      expect(result.errors, isEmpty);
    });

    test("`..` goes up and the folders search the include directories", () {
      final sources = MakiMemorySources({
        "skin/scripts/main.m":
            '#include "../shared.mi"\n#include <inc.mi>\n'
            "System.onScriptLoaded() { a(); b(); }\n",
        "skin/shared.mi": "a() { }\n",
        "lib/inc.mi": "b() { }\n",
      });
      expect(
        analyzeMaki(sources, "skin/scripts/main.m").errors,
        isNotEmpty,
        reason: "inc.mi is not found without a directory to search",
      );
      expect(
        analyzeMaki(
          sources,
          "skin/scripts/main.m",
          includeDirectories: ["lib"],
        ).errors,
        isEmpty,
      );
    });

    test("a path with an enclosing folder is found above it", () {
      final result = analyzeMaki(
        MakiMemorySources({
          "skin/scripts/main.m":
              '#include "scripts/x.mi"\nSystem.onScriptLoaded() { f(); }\n',
          "skin/scripts/x.mi": "f() { }\n",
        }),
        "skin/scripts/main.m",
      );
      expect(result.errors, isEmpty);
    });

    test("backslashes and ./ are the same path", () {
      final sources = MakiMemorySources({r"a\b\c.mi": "x"});
      expect(sources.read("./a/b/c.mi"), "x");
      expect(sources.read("a/b/../b/c.mi"), "x");
    });
  });
}

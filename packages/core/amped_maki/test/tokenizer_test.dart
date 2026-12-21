import "dart:io";

import "package:amped_maki/amped_maki_core.dart";
import "package:test/test.dart";

List<(MakiTokenKind, String)> _split(String source) => [
  for (final t in tokenizeMaki(source)) (t.kind, t.text(source)),
];

void main() {
  test("a handler is split into its parts", () {
    expect(_split("Timer.onTimer() { x = 5; }"), [
      (MakiTokenKind.className, "Timer"),
      (MakiTokenKind.operator, "."),
      (MakiTokenKind.identifier, "onTimer"),
      (MakiTokenKind.operator, "("),
      (MakiTokenKind.operator, ")"),
      (MakiTokenKind.operator, "{"),
      (MakiTokenKind.identifier, "x"),
      (MakiTokenKind.operator, "="),
      (MakiTokenKind.number, "5"),
      (MakiTokenKind.operator, ";"),
      (MakiTokenKind.operator, "}"),
    ]);
  });

  test("keywords, types and class names are told apart, in any case", () {
    expect(_split("Global Int a; IF while STRING Button"), [
      (MakiTokenKind.keyword, "Global"),
      (MakiTokenKind.type, "Int"),
      (MakiTokenKind.identifier, "a"),
      (MakiTokenKind.operator, ";"),
      (MakiTokenKind.keyword, "IF"),
      (MakiTokenKind.keyword, "while"),
      (MakiTokenKind.type, "STRING"),
      (MakiTokenKind.className, "Button"),
    ]);
  });

  test("numbers: int, hex and float", () {
    expect(_split("1 0x1F 2.5 .5 3e"), [
      (MakiTokenKind.number, "1"),
      (MakiTokenKind.number, "0x1F"),
      (MakiTokenKind.number, "2.5"),
      (MakiTokenKind.number, ".5"),
      (MakiTokenKind.number, "3"),
      (MakiTokenKind.identifier, "e"),
    ]);
  });

  test("strings keep their escapes and stop at the end of the line", () {
    expect(
      _split(
        r'a = "x \" y"; b = "open'
        "\nc",
      ),
      [
        (MakiTokenKind.identifier, "a"),
        (MakiTokenKind.operator, "="),
        (MakiTokenKind.string, r'"x \" y"'),
        (MakiTokenKind.operator, ";"),
        (MakiTokenKind.identifier, "b"),
        (MakiTokenKind.operator, "="),
        (MakiTokenKind.string, '"open'),
        (MakiTokenKind.identifier, "c"),
      ],
    );
  });

  test("comments: line, block across lines, and one never closed", () {
    expect(_split("a // x\n/* y\nz */ b /* open\nc"), [
      (MakiTokenKind.identifier, "a"),
      (MakiTokenKind.comment, "// x"),
      (MakiTokenKind.comment, "/* y\nz */"),
      (MakiTokenKind.identifier, "b"),
      (MakiTokenKind.comment, "/* open\nc"),
    ]);
  });

  test("a // inside a string is not a comment", () {
    expect(_split('s = "a // b";'), [
      (MakiTokenKind.identifier, "s"),
      (MakiTokenKind.operator, "="),
      (MakiTokenKind.string, '"a // b"'),
      (MakiTokenKind.operator, ";"),
    ]);
  });

  test("preprocessor lines, with a trailing comment apart", () {
    expect(_split("#include <lib/std.mi> // headers\n  #define X 1\nx = #;"), [
      (MakiTokenKind.preprocessor, "#include <lib/std.mi>"),
      (MakiTokenKind.comment, "// headers"),
      (MakiTokenKind.preprocessor, "#define X 1"),
      (MakiTokenKind.identifier, "x"),
      (MakiTokenKind.operator, "="),
      (MakiTokenKind.operator, "#"),
      (MakiTokenKind.operator, ";"),
    ]);
  });

  test("two-character operators are one token", () {
    expect(_split("a <= b && c++"), [
      (MakiTokenKind.identifier, "a"),
      (MakiTokenKind.operator, "<="),
      (MakiTokenKind.identifier, "b"),
      (MakiTokenKind.operator, "&&"),
      (MakiTokenKind.identifier, "c"),
      (MakiTokenKind.operator, "++"),
    ]);
  });

  test("nothing it is given makes it fail, and offsets cover the text", () {
    const source = '§ \u0000 "x\n/* y';
    final tokens = tokenizeMaki(source);
    expect(tokens, isNotEmpty);
    var at = 0;
    for (final token in tokens) {
      expect(token.start, greaterThanOrEqualTo(at));
      expect(token.end, lessThanOrEqualTo(source.length));
      at = token.end;
    }
    expect(tokenizeMaki(""), isEmpty);
  });

  test("the web library does not reach for the file system", () {
    // dart:io is not there on the web; only the files that library is made
    // of are looked at.
    final lib = Directory("lib/src");
    final needsFiles = {
      "compile_file.dart",
      "file_sources.dart",
      "runtime_names.dart",
    };
    for (final file in lib.listSync().whereType<File>()) {
      final name = file.uri.pathSegments.last;
      if (needsFiles.contains(name)) continue;
      expect(
        file.readAsStringSync(),
        isNot(contains('import "dart:io"')),
        reason: name,
      );
    }
  });
}

import "package:amped_code_editor/amped_code_editor.dart";
import "package:amped_theme/amped_theme.dart";
import "package:flutter/widgets.dart";
import "package:flutter_test/flutter_test.dart";

void main() {
  test("each language colors its own parts", () {
    Set<String> kinds(CodeLanguage language, String source) => {
      for (final span in language.highlight(source)) span.kind,
    };
    expect(
      kinds(CodeLanguage.maki, 'int a = 1; // "x"'),
      containsAll(["type", "number", "comment"]),
    );
    expect(
      kinds(CodeLanguage.xml, '<!-- c --><a b="c"/>'),
      containsAll(["comment", "tag", "string", "attribute"]),
    );
    expect(kinds(CodeLanguage.preset, "// hello"), {"comment"});
    expect(kinds(CodeLanguage.plain, "int a"), isEmpty);
  });

  List<(String, String)> parts(CodeLanguage language, String source) => [
    for (final span in language.highlight(source))
      (source.substring(span.start, span.end), span.kind),
  ];

  test("settings show sections, keys, values and comments apart", () {
    expect(
      parts(CodeLanguage.ini, "[Text]\r\nNormal=#4FD1C5\nFont=Arial\n; note\n"),
      [
        ("[Text]", "header"),
        ("Normal", "property"),
        ("=", "operator"),
        ("#4FD1C5", "color"),
        ("Font", "property"),
        ("=", "operator"),
        ("Arial", "value"),
        ("; note", "comment"),
      ],
    );
  });

  test("visualization colors show numbers, commas and comments", () {
    expect(parts(CodeLanguage.visColors, "24,33,41 // bg\n"), [
      ("24", "number"),
      (",", "operator"),
      ("33", "number"),
      (",", "operator"),
      ("41", "number"),
      ("// bg", "comment"),
    ]);
  });

  test("a script tells its names apart", () {
    final found = parts(
      CodeLanguage.maki,
      "/// Doc\n"
      "#define SPEED 5\n"
      "Function int twice(int n);\n"
      "int twice(int n) { if (true) return n * SPEED; }\n"
      "System.onScriptLoaded() { count = twice(getPlayItemLength()); "
      "a.setDelay(MAX_WAIT); a.speed = null; }\n",
    ).toSet();
    expect(
      found,
      containsAll([
        ("/// Doc", "docComment"),
        ("Function", "keyword"),
        ("int", "type"),
        ("if", "control"),
        ("return", "control"),
        ("true", "constant"),
        ("null", "constant"),
        ("System", "type"),
        ("twice", "function"),
        ("getPlayItemLength", "builtin"),
        ("onScriptLoaded", "builtin"),
        ("setDelay", "builtin"),
        ("n", "parameter"),
        ("SPEED", "constant"),
        ("MAX_WAIT", "constant"),
        ("count", "variable"),
        ("speed", "property"),
        ("(", "punctuation"),
        (";", "punctuation"),
        ("*", "operator"),
        ("=", "operator"),
      ]),
    );
  });

  test("a preset colors its own variables and punctuation", () {
    final found = parts(
      CodeLanguage.preset,
      "amped-preset 1\n[init]\nspin = sin(1, 2)\n",
    );
    expect(
      found,
      containsAll([
        ("spin", "variable"),
        ("sin", "function"),
        ("(", "punctuation"),
        (",", "punctuation"),
      ]),
    );
  });

  test("Amped's colors cover every kind a language gives", () {
    const sources = {
      CodeLanguage.maki: "/** d */ int a = b(c.d) + E_F; // x\n#include \"a\"",
      CodeLanguage.xml: '<!-- c --><a b="c"/>',
      CodeLanguage.preset: 'amped-preset 1\nname: x\n[init]\na = sin(#000000)',
      CodeLanguage.ini: "[a]\nb=c\nd=#000000",
      CodeLanguage.visColors: "1,2,3",
    };
    for (final palette in [AmpedPalette.site, AmpedPalette.light]) {
      for (final MapEntry(:key, :value) in sources.entries) {
        for (final span in key.highlight(value)) {
          expect(palette.syntax, contains(span.kind));
        }
      }
    }
  });

  test("comments follow the language", () {
    const value = TextEditingValue(
      text: "  <a/>",
      selection: TextSelection.collapsed(offset: 2),
    );
    final commented = toggleComment(value, CodeLanguage.xml.comments);
    expect(commented.text, "  <!-- <a/> -->");
    expect(
      toggleComment(commented, CodeLanguage.xml.comments).text,
      value.text,
    );
    expect(toggleComment(value, CodeLanguage.plain.comments).text, value.text);
    final block = toggleBlockComment(
      const TextEditingValue(
        text: "a b c",
        selection: TextSelection(baseOffset: 2, extentOffset: 3),
      ),
      CodeLanguage.maki.comments,
    );
    expect(block.text, "a /* b */ c");
    expect(
      toggleBlockComment(block, CodeLanguage.maki.comments).text,
      "a b c",
    );
  });
}

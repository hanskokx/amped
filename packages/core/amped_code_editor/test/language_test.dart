import "package:amped_code_editor/amped_code_editor.dart";
import "package:flutter/widgets.dart";
import "package:flutter_test/flutter_test.dart";

void main() {
  test("each language colors its own parts", () {
    Set<String> kinds(CodeLanguage language, String source) => {
      for (final span in language.highlight(source)) span.kind,
    };
    expect(
      kinds(CodeLanguage.maki, 'int a = 1; // "x"'),
      containsAll(["property", "number", "comment"]),
    );
    expect(
      kinds(CodeLanguage.xml, '<!-- c --><a b="c"/>'),
      containsAll(["comment", "keyword", "string", "property"]),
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

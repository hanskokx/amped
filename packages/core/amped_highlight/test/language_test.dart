import "package:amped_highlight/amped_highlight.dart";
import "package:test/test.dart";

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

  test("XML is split into tags, attributes, strings and comments", () {
    const source = '<!-- a --><a id="x">say "no"</a><b/>';
    expect(
      [for (final t in tokenizeXml(source)) t.text(source)],
      ["<!-- a -->", "<a", "id", '"x"', ">", "</a", ">", "<b", "/>"],
    );
  });
}

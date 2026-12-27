import "package:amped_preset/amped_preset.dart";
import "package:test/test.dart";

const _source = '''
amped-preset 1
name: Ring

slider radius "Ring size" 10..100 = 50

[init]
spin = 0

[frame]
spin += dt * (0.5 + bass)

[shape ring]
points: 100
r = radius / 100 + wave(abs(i * 2 - 1)) * 0.2
x = r * cos(i * tau + spin)
y = r * sin(i * tau + spin) // radius of spin
''';

void main() {
  PresetLanguageService at([String source = _source]) =>
      PresetLanguageService(source);

  /// The offset just after [text] in the source.
  int after(String text, [String source = _source]) =>
      source.indexOf(text) + text.length;

  Set<String> labels(String typed) {
    final source = "$_source$typed";
    return {
      for (final c in at(source).completionsAt(source.length).items) c.label,
    };
  }

  test("says why a preset does not load", () {
    expect(at().error, isNull);
    expect(at("nonsense").error?.line, 1);
  });

  test("completes the names of a block, and the word typed", () {
    const source = "${_source}color = hs";
    final found = at(source).completionsAt(source.length);
    expect(found.start, source.length - 2);
    expect([for (final c in found.items) c.label], ["hsv"]);
    expect(
      labels("color = "),
      containsAll(["n", "color", "radius", "spin", "r", "hsv", "bass"]),
    );
    expect(labels("color = "), isNot(contains("rad")));
    expect(labels(""), contains("points"));
  });

  test("completes blocks, and what comes before the first", () {
    expect(labels("["), {"init", "frame", "warp", "palette", "shape"});
    const top = "amped-preset 1\n";
    expect(
      {for (final c in at(top).completionsAt(top.length).items) c.label},
      containsAll(["name", "slider"]),
    );
  });

  test("completes nothing in a comment or a string", () {
    expect(labels("// si"), isEmpty);
    expect(labels('x = "si'), isEmpty);
  });

  test("describes functions, controls, inputs and variables", () {
    String? hover(String text) => at().hoverAt(after(text))?.text;
    expect(hover("wav"), startsWith("wave(p)"));
    expect(hover("r = radiu"), 'slider radius "Ring size" 10..100 = 50');
    expect(hover("dt * (0.5 + bas"), "bass: bass level, 0 to 1");
    expect(hover("[frame]\nspi"), "spin = 0");
    expect(hover("amped-pre"), isNull);
  });

  test("says what is written above and beside a declaration", () {
    const source =
        "amped-preset 1\n"
        "// The ring.\n"
        "\n"
        "/// How wide it is,\n"
        "// in percent.\n"
        'slider radius "Ring size" 10..100 = 50 // try 80\n'
        "[init]\n"
        "/// This is a docstring\n"
        "// This is a comment\n"
        "spin = 0\n"
        "[frame]\n"
        "// Not where it is declared.\n"
        "spin += radius + bass\n";
    String? comment(String word) =>
        at(source).hoverAt(source.lastIndexOf(word) + 1)?.comment;
    expect(comment("spin"), "This is a docstring\nThis is a comment");
    expect(comment("radius"), "How wide it is,\nin percent.\ntry 80");
    // Amped's own names are not the file's to describe.
    expect(comment("bass"), "");
  });

  test("finds where a name is declared and where it is used", () {
    final declared = at().definitionAt(after("r = radiu"))!;
    expect(declared.offset, _source.indexOf("radius"));
    // In code only: not the comment, and not the string.
    expect(at().referencesAt(after("r = radiu")), hasLength(2));
    expect(at().referencesAt(after("[init]\nspi")), hasLength(4));
    expect(at().definitionAt(after("dt * (0.5 + bas")), isNull);
  });

  test("outlines the controls and blocks", () {
    expect(
      [for (final s in at().outline) s.name],
      [
        "radius",
        "init",
        "frame",
        "shape ring",
      ],
    );
  });

  test("shows the call around the caret and its argument", () {
    PresetCall? call(String line) => at(line).callAt(line.length);
    expect(call("x = clamp(a, (b + 1), ")?.label, "clamp(a, low, high)");
    expect(call("x = clamp(a, (b + 1), ")?.active, 2);
    expect(call("x = wave(")?.parameters, ["p"]);
    expect(call("x = min(max(1, 2), ")?.label, "min(a, b)");
    expect(call("x = (1 + "), isNull);
    expect(call("x = 1"), isNull);
  });
}

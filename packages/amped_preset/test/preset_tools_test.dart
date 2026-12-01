import "dart:io";
import "dart:math";

import "package:amped_preset/amped_preset.dart";
import "package:test/test.dart";

import "web_parity/render.dart";

/// The app's presets, from the package's folder (as CI runs the tests) or
/// the repository's.
final String _presets = Directory("assets/visualizers").existsSync()
    ? "assets/visualizers"
    : "../../assets/visualizers";

String _bundled(String name) =>
    File("$_presets/$name.ampvis").readAsStringSync();

/// [source] with its spacing thrown about: no indentation, extra blank lines,
/// and CRLF line ends.
String _jumbled(String source) {
  final lines = source.split("\n");
  final out = <String>[lines.first];
  for (final line in lines.skip(1)) {
    final comment = presetCommentStart(line);
    var code = comment < 0 ? line : line.substring(0, comment);
    // Only code can lose the spaces round its symbols.
    if (code.contains(" = ") &&
        !code.contains('"') &&
        !code.contains(RegExp(r"^[a-z]+:"))) {
      code = code.replaceAllMapped(
        RegExp(r" ?([=+*/,()<>]) ?"),
        (m) => m[1]!,
      );
    }
    final rest = comment < 0 ? "" : line.substring(comment);
    out.add("   ${"$code$rest".trimLeft()}   ");
    if (line.trim().isEmpty) out.add("");
  }
  return "${out.join("\r\n")}\r\n\r\n\r\n";
}

List<String> _renders(String source) {
  final lines = <String>[];
  renderCases([Case("p", source, frames: 150)], lines.add);
  return lines;
}

List<String> _comments(String source) => [
  for (final line in source.split("\n"))
    if (presetCommentStart(line) case final at when at >= 0)
      line.substring(at).trimRight(),
];

PresetError _errorOf(String source) {
  try {
    Preset.parse(source);
  } on PresetError catch (error) {
    return error;
  }
  fail("Loaded:\n$source");
}

String? _helpFor(String body) {
  final source = "amped-preset 1\nname: Test\n$body[shape s]\npoints: 1\n";
  return presetErrorHelp(_errorOf(source), source);
}

void main() {
  group("formatting", () {
    for (final name in bundledPresets) {
      group(name, () {
        final source = _bundled(name);
        for (final (kind, text) in [
          ("as shipped", source),
          ("jumbled", _jumbled(source)),
        ]) {
          test("$kind: draws the same, keeps comments, settles at once", () {
            final formatted = formatPreset(text);
            expect(presetSignature(formatted), presetSignature(source));
            expect(formatPreset(formatted), formatted);
            expect(_comments(formatted), _comments(text));
            expect(_renders(formatted), _renders(source));
          });
        }
      });
    }

    test("lays out spacing, indentation and blank lines", () {
      const source =
          "amped-preset   1\nname:   My preset  \n"
          'slider   wide  "Ring   size"   1 .. 9=4\n'
          'choice k "K" "a|b"|"c"="c"\n'
          'color c "C" =#FF8800\n'
          "[frame]\n"
          "a=-time*(2+ -bass)^-2   // why\n"
          "repeat 3   as  j\n"
          "a+=max( j ,\n"
          "not(a<=-1 or(a==2))\n"
          ")\n"
          "end\n"
          "\n\n\n"
          "// the shape\n"
          "[  shape   s ]\n"
          "points:3\n"
          "keep :v , w\n"
          "x=rand()-a\n";
      // "keep :" has a space the parser doesn't take.
      final valid = source.replaceFirst("keep :", "keep:");
      expect(
        formatPreset(valid),
        "amped-preset 1\nname: My preset\n"
        'slider wide "Ring   size" 1..9 = 4\n'
        'choice k "K" "a|b" | "c" = "c"\n'
        'color c "C" = #FF8800\n'
        "\n"
        "[frame]\n"
        "a = -time * (2 + -bass) ^ -2  // why\n"
        "repeat 3 as j\n"
        "  a += max(j,\n"
        "    not (a <= -1 or (a == 2))\n"
        "  )\n"
        "end\n"
        "\n"
        "// the shape\n"
        "[shape s]\n"
        "points: 3\n"
        "keep: v, w\n"
        "x = rand() - a\n",
      );
    });

    test("a comment keeps its column, and an address stays whole", () {
      const source =
          "amped-preset 1\nname: A\ndescription: see https://a.test // x\n"
          "[shape s]\npoints: 2\nx=1          // one\ny = 2 // two\n";
      expect(
        formatPreset(source),
        "amped-preset 1\nname: A\ndescription: see https://a.test // x\n"
        "\n[shape s]\npoints: 2\nx = 1        // one\ny = 2  // two\n",
      );
    });

    test("a preset that doesn't load is not formatted", () {
      expect(
        () => formatPreset("amped-preset 1\nname: a\n"),
        throwsA(isA<PresetError>()),
      );
    });

    test("random spacing never changes what is read", () {
      final random = Random(3);
      for (final name in bundledPresets) {
        final source = _bundled(name);
        for (var round = 0; round < 5; round++) {
          final spaced = [
            for (final line in source.split("\n"))
              "${" " * random.nextInt(4)}$line${" " * random.nextInt(3)}",
          ].join("\n").replaceFirst(RegExp("^ +"), "");
          final formatted = formatPreset(spaced);
          expect(presetSignature(formatted), presetSignature(source));
          expect(formatPreset(formatted), formatted);
        }
      }
    });

    test("the signature changes with the code, not the comments", () {
      final source = _bundled("waveform");
      expect(
        presetSignature("$source\n// more\n\n"),
        presetSignature(source),
      );
      expect(
        presetSignature(source.replaceFirst("points: ", "points: 1")),
        isNot(presetSignature(source)),
      );
    });
  });

  group("highlighting", () {
    for (final name in bundledPresets) {
      test("$name: spans are in order, apart and inside the text", () {
        final source = _bundled(name);
        var end = 0;
        for (final span in highlightPreset(source)) {
          expect(span.start, greaterThanOrEqualTo(end));
          expect(span.end, greaterThan(span.start));
          expect(span.end, lessThanOrEqualTo(source.length));
          end = span.end;
        }
      });
    }

    test("names each kind", () {
      const source =
          'amped-preset 1\nname: a // b\ncolor tint "T" = #ff0000\n'
          "[shape s] // c\npoints: 2\nx = sin(time) * tint and y + mine\n";
      expect(
        [
          for (final span in highlightPreset(source))
            "${source.substring(span.start, span.end)}:${span.kind.name}",
        ],
        [
          "amped-preset 1:keyword",
          "name::property",
          " a // b:value",
          "color:keyword",
          "tint:control",
          '"T":string',
          "=:operator",
          "#ff0000:color",
          "[shape s]:header",
          "// c:comment",
          "points::property",
          " 2:value",
          "x:builtin",
          "=:operator",
          "sin:function",
          "time:builtin",
          "*:operator",
          "tint:control",
          "and:keyword",
          "y:builtin",
          "+:operator",
        ],
      );
    });

    test("takes any text", () {
      for (final text in ["", "\n\n", '"', "[", "x = (((", "é # \$ \r\n //"]) {
        highlightPreset(text);
      }
    });
  });

  group("error help", () {
    final cases = <String, String>{
      "[frame]\nspin += 1\n": "spin = 0",
      "[frame]\na = trebel\n": 'Did you mean "treble"?',
      "[frame]\na = Bass\n": 'Did you mean "bass"?',
      "[frame]\nlevel = 1\na = levle\n": 'Did you mean "level"?',
      "[frame]\na = sqr(2)\n": "sqrt(a)",
      "[frame]\na = sin(1, 2)\n": "It is called as sin(a).",
      "[frame]\na = 1;\n": "without a semicolon",
      "[frame]\na = 1 < 2 < 3\n": "and x < 1",
      "[frame]\na = rgb(1,1,1) * 2\n": "mix(a, b, t)",
      "[frame]\nrepeat 2 as k\n": '"end"',
      "colour: 1\n": "",
    };
    cases.forEach((body, help) {
      test(body, () {
        if (help.isEmpty) {
          expect(_helpFor(body), isNull);
        } else {
          expect(_helpFor(body), contains(help));
        }
      });
    });

    test("offers no guess when nothing is near", () {
      expect(_helpFor("[frame]\na = zzzzzzzz\n"), contains("Check the"));
    });

    test("every function has its form", () {
      for (final MapEntry(:key, :value) in presetSignatures.entries) {
        expect(value, startsWith("$key("));
      }
    });
  });
}

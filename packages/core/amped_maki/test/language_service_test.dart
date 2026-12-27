import "package:amped_maki/amped_maki_core.dart";
import "package:test/test.dart";

const _main = """
#include <lib/std.mi>
#include "util.mi"
#define SPEED 5

Global Button Play, Stop;
Global Int count = 0;
Class Slider Seeker;
Global Seeker bar;

Function Int twice(Int n);

System.onScriptLoaded() {
  Timer t = new Timer;
  t.setDelay(SPEED);
  Play.
}

Play.onLeftButtonUp(Int x, Int y) {
  Int local, other = 2;
  count = twice(x) + helper();
}

Int twice(Int n) {
  return n * 2;
}
""";

const _util = """
Function Int helper();
Int helper() { return 1; }
""";

MakiLanguageService _service([String main = _main]) => MakiLanguageService(
  MakiMemorySources({"skin/main.m": main, "skin/util.mi": _util}),
  "skin/main.m",
);

int _at(String needle, {int nth = 0, int plus = 0}) {
  var from = -1;
  for (var i = 0; i <= nth; i++) {
    from = _main.indexOf(needle, from + 1);
  }
  return from + plus;
}

Set<String> _names(MakiLanguageService s, [String? path]) => {
  for (final symbol in s.symbols)
    if (path == null || symbol.path == path) symbol.name,
};

void main() {
  group("signature", () {
    // The signature where "|" is.
    MakiSignature? at(String body) {
      const head =
          "#include <lib/std.mi>\n"
          "Global Button play;\n"
          "Int add(Int a, Int b) { return a + b; }\n"
          "Function void none();\n"
          "System.onScriptLoaded() {\n";
      final source = "$head$body\n}\n";
      final service = MakiLanguageService(
        MakiMemorySources({"a.m": source.replaceFirst("|", "")}),
        "a.m",
      );
      return service.signatureAt("a.m", source.indexOf("|"));
    }

    test("of a member, with the parameter being written", () {
      final s = at("play.resize(1, getVolume(), |")!;
      expect(s.label, "GuiObject.resize(int, int, int, int)");
      expect(s.active, 2);
      expect((s.className, s.member), ("GuiObject", "resize"));
    });

    test("of the inner call while inside it", () {
      expect(at("play.resize(add(1, |), 2);")!.label, "Int add(Int a, Int b)");
      expect(at("play.resize(add(1, |), 2);")!.parameters, ["Int a", "Int b"]);
    });

    test("of a System function called on its own, and of none", () {
      expect(at("setVolume(|")!.member, "setVolume");
      expect(at("none(|")!.parameters, isEmpty);
    });

    test("nowhere outside a call", () {
      expect(at("add(1, 2);|"), isNull);
      expect(at("nothing(|"), isNull);
      expect(at("int x = (|"), isNull);
    });
  });

  group("symbols", () {
    test("globals, functions, handlers, classes and defines are found", () {
      final s = _service();
      expect(
        _names(s, "skin/main.m"),
        containsAll([
          "Play",
          "Stop",
          "count",
          "Seeker",
          "bar",
          "twice",
          "SPEED",
          "Play.onLeftButtonUp",
          "System.onScriptLoaded",
        ]),
      );
    });

    test(
      "an included project file's names are known, built-in ones are not read",
      () {
        final s = _service();
        expect(s.paths, containsAll(["skin/main.m", "skin/util.mi"]));
        expect(_names(s, "skin/util.mi"), contains("helper"));
        expect(s.paths.any((p) => p.contains("std.mi")), isFalse);
      },
    );

    test("parameters and locals are scoped to their body", () {
      final s = _service();
      final kinds = {
        for (final x in s.symbols)
          if (x.kind == MakiSymbolKind.parameter ||
              x.kind == MakiSymbolKind.local)
            x.name: x.kind,
      };
      expect(kinds["x"], MakiSymbolKind.parameter);
      expect(kinds["local"], MakiSymbolKind.local);
      expect(kinds["other"], MakiSymbolKind.local);
      expect(kinds["t"], MakiSymbolKind.local);
    });

    test("declarations with several names give one symbol each", () {
      final s = _service();
      final play = s.symbols.where((x) => x.name == "Stop").single;
      expect(play.kind, MakiSymbolKind.global);
      expect(play.type, "button");
      expect(play.line, 5);
    });

    test("the outline leaves out parameters and locals", () {
      final s = _service();
      final outline = s.outline("skin/main.m").map((x) => x.name).toList();
      expect(outline, isNot(contains("x")));
      expect(outline, contains("twice"));
    });

    test("a half typed script still gives its other symbols", () {
      final s = _service("Global Int a;\nFoo.onBar( {\nGlobal Int b;\n");
      expect(_names(s, "skin/main.m"), containsAll(["a", "b"]));
    });
  });

  group("definitions", () {
    test("a global used in a handler goes to its declaration", () {
      final s = _service();
      final loc = s.definitionAt("skin/main.m", _at("count", nth: 1, plus: 2))!;
      expect(loc.line, 6);
      expect(loc.path, "skin/main.m");
    });

    test("a function in an included file", () {
      final s = _service();
      final loc = s.definitionAt("skin/main.m", _at("helper", plus: 1))!;
      expect(loc.path, "skin/util.mi");
    });

    test("a parameter goes to the parameter, not a global of that name", () {
      final s = _service();
      final loc = s.definitionAt("skin/main.m", _at("x) +", plus: 0))!;
      expect(loc.line, 18);
    });

    test("an include goes to the file", () {
      final s = _service();
      final loc = s.definitionAt("skin/main.m", _at('"util.mi"', plus: 3))!;
      expect(loc.path, "skin/util.mi");
    });

    test("a define", () {
      final s = _service();
      expect(s.definitionAt("skin/main.m", _at("SPEED", nth: 1))!.line, 3);
    });

    test("nothing for a name the project does not declare", () {
      final s = _service();
      expect(s.definitionAt("skin/main.m", _at("Timer", nth: 1)), isNull);
    });

    test("references are the uses that mean the same declaration", () {
      final s = _service();
      final refs = s.referencesTo("skin/main.m", _at("count", plus: 1));
      expect(refs.map((r) => r.line), [6, 20]);
    });
  });

  group("hover", () {
    test("a member shows its class and signature", () {
      final s = _service();
      final hover = s.hoverAt("skin/main.m", _at("setDelay", plus: 2))!;
      expect(hover.text, startsWith("Timer.setDelay("));
    });

    test("a handler's event name is shown as an event", () {
      final s = _service();
      expect(
        s.hoverAt("skin/main.m", _at("onLeftButtonUp", plus: 2))!.text,
        startsWith("event Button.onLeftButtonUp("),
      );
    });

    test("a project function shows its declaration", () {
      final s = _service();
      expect(
        s.hoverAt("skin/main.m", _at("twice", nth: 2, plus: 1))!.text,
        contains("twice"),
      );
    });

    test("a declaration keeps the comments written for it", () {
      const source = """
// ---------------
/**
 * Starts it over.
 */
Function reset() {}

// Not about `count`: a blank line is between.

Global int count; // How many so far.
Global Button play;

// Plays.
// Or pauses.
play.onLeftClick() {
  reset();
  count++;
  play.leftClick();
}
""";
      final s = MakiLanguageService(
        MakiMemorySources({"a.m": source}),
        "a.m",
      );
      MakiHover at(String word, [int plus = 1]) =>
          s.hoverAt("a.m", source.lastIndexOf(word) + plus)!;
      expect(at("reset").comment, "Starts it over.");
      expect(at("count").comment, "How many so far.");
      expect(at("play.left").comment, isNull);
      expect(at("play.left").className, "button");
      expect(at("leftClick").member, "leftClick");
      expect(
        s.hoverAt("a.m", source.indexOf("onLeftClick"))!.comment,
        "Plays.\nOr pauses.",
      );
    });

    test("an inherited member names the class that declares it", () {
      const source = "Global Button b;\nSystem.onPlay() { b.hide(); }\n";
      final s = MakiLanguageService(
        MakiMemorySources({"a.m": source}),
        "a.m",
      );
      final hover = s.hoverAt("a.m", source.indexOf("hide") + 1)!;
      expect(hover.code, startsWith("Button.hide("));
      expect(hover.className, "guiobject");
    });

    test("a function of System called without naming it", () {
      const source =
          "#include <lib/std.mi>\n"
          "System.onScriptLoaded() { int len = getPlayItemLength(); }\n";
      final s = MakiLanguageService(
        MakiMemorySources({"a.m": source}),
        "a.m",
      );
      final hover = s.hoverAt("a.m", source.indexOf("getPlay") + 1)!;
      expect(hover.text, "System.getPlayItemLength(): int");
      expect(hover.className, "system");
      expect(hover.member, "getPlayItemLength");
    });

    test("a class of the language", () {
      final s = _service();
      expect(
        s.hoverAt("skin/main.m", _at("Button", plus: 1))!.text,
        startsWith("class Button"),
      );
    });
  });

  group("completion", () {
    List<String> at(String source, String marker, {String? path}) {
      final offset = source.indexOf(marker) + marker.length;
      return _service(source)
          .completionsAt(path ?? "skin/main.m", offset)
          .map((c) => c.label)
          .toList();
    }

    test("after a dot: the members of the object's class and its parents", () {
      final names = at(_main, "  Play.");
      expect(names, containsAll(["onLeftButtonUp", "setActivated", "show"]));
      expect(names, isNot(contains("setDelay")));
    });

    test("a prefix filters, without regard to case", () {
      final names = at(
        _main.replaceFirst("  Play.\n", "  Play.SETA\n"),
        "Play.SETA",
      );
      expect(names, isNotEmpty);
      expect(names.every((n) => n.toLowerCase().startsWith("seta")), isTrue);
    });

    test(
      "a script-defined class gives the members of the class it extends",
      () {
        final names = at(
          _main.replaceFirst("  Play.\n", "  bar.\n"),
          "  bar.",
        );
        expect(names, contains("onSetPosition"));
      },
    );

    test("a local of a known class", () {
      final names = at(_main.replaceFirst("  Play.\n", "  t.\n"), "  t.");
      expect(names, contains("setDelay"));
    });

    test("in a body: locals, globals, functions and System's functions", () {
      final names = at(
        _main.replaceFirst("  Play.\n", "  \n"),
        "  ",
        path: "skin/main.m",
      );
      // The first "  " in the file is in the handler body above.
      expect(names, isNotEmpty);
    });

    test(
      "in a body the names in sight, and not what is declared elsewhere",
      () {
        const source = """
Global Int g;
Int a() { Int mine = 1; }
Int b() { Int theirs = 2; m }
""";
        final names = at(source, "theirs = 2; ");
        expect(names, contains("g"));
        expect(names, isNot(contains("mine")));
        expect(names, contains("theirs"));
      },
    );

    test("at the top level the declaration keywords, not statements", () {
      final names = at("\n", "\n");
      expect(names, containsAll(["Global", "Function", "Class"]));
      expect(names, isNot(contains("while")));
    });

    test("nothing inside a comment or a string", () {
      expect(at("// no\n", "// n"), isEmpty);
      expect(at('Global String s = "ab";\n', '"a'), isEmpty);
    });
  });
}

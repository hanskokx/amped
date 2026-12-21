import "package:amped_maki/amped_maki.dart";
import "package:test/test.dart";

const _main = """
#include "lib/std.mi"
#include "helper.m"
Global Int total;
Global Timer t;

Int add(Int a, Int b) {
  Int sum;
  sum = a + b;
  return sum;
}

System.onScriptLoaded() {
  Int x;
  x = add(1, 2);
  total = x;
}

t.onTimer() {
  total++;
}
""";

const _helper = """
Int twice(Int n) {
  return n * 2;
}
""";

final _files = {"main.m": _main, "helper.m": _helper};

MakiCompilation _compile({required bool debugInfo}) => analyzeMaki(
  MakiMemorySources(_files),
  "main.m",
  debugInfo: debugInfo,
);

void main() {
  group("debug info", () {
    test("the binary is byte-identical with and without the table", () {
      final without = _compile(debugInfo: false);
      final with_ = _compile(debugInfo: true);
      expect(without.ok, isTrue, reason: "${without.diagnostics}");
      expect(without.debugInfo, isNull);
      expect(with_.debugInfo, isNotNull);
      expect(with_.binary, without.binary);
      expect(
        compileMakiSources(MakiMemorySources(_files), "main.m"),
        without.binary,
      );
    });

    test("maps statements to file, line and column", () {
      final info = _compile(debugInfo: true).debugInfo!;
      expect(info.files, containsAll(["main.m", "helper.m"]));
      final main = info.files.indexOf("main.m");
      final lines = [
        for (final e in info.lines)
          if (e.file == main) e.line,
      ];
      // add's header, its two statements and its closing brace (`Int sum;`
      // has no code of its own), then the handlers' statements and braces.
      expect(lines, containsAllInOrder([6, 8, 9, 10, 14, 15, 16, 19, 20]));
      final sum = info.lines.firstWhere((e) => e.line == 8);
      expect(sum.column, 3);
    });

    test("names functions, handlers and variables", () {
      final info = _compile(debugInfo: true).debugInfo!;
      expect(info.functions.map((f) => f.name).skipWhile((n) => n != "twice"), [
        "twice",
        "add",
        "System.onScriptLoaded",
        "t.onTimer",
      ]);
      String describe(MakiVariableEntry v) =>
          "${v.function ?? "-"}:${v.name}${v.isParameter ? "*" : ""}";
      final names = info.variables.map(describe).toList();
      expect(
        names,
        containsAll([
          "-:total",
          "-:t",
          "add:a*",
          "add:b*",
          "add:sum",
          "System.onScriptLoaded:x",
          "twice:n*",
        ]),
      );
    });

    test("finds the line and function at an offset", () {
      final info = _compile(debugInfo: true).debugInfo!;
      final add = info.functions.firstWhere((f) => f.name == "add");
      expect(info.functionAt(add.start)?.name, "add");
      expect(info.functionAt(add.end - 1)?.name, "add");
      expect(info.lineAt(add.start)?.line, 6);
      expect(info.lineAt(-1), isNull);
    });

    test("offsetsForLine uses the next line with code", () {
      final info = _compile(debugInfo: true).debugInfo!;
      expect(info.offsetsForLine("main.m", 8), hasLength(1));
      // Lines 11 to 13 hold no code; the handler's first statement is on 14.
      expect(
        info.offsetsForLine("main.m", 11),
        info.offsetsForLine("main.m", 14),
      );
      expect(info.offsetsForLine("main.m", 999), isEmpty);
      expect(info.offsetsForLine("nope.m", 1), isEmpty);
    });

    test("round trips through JSON", () {
      final info = _compile(debugInfo: true).debugInfo!;
      final back = MakiDebugInfo.fromJson(info.toJson());
      expect(back.toJson(), info.toJson());
      expect(back.lines, info.lines);
    });

    test("entries compare by value and print their place", () {
      const a = MakiLineEntry(4, 0, 2, 3);
      expect(a, const MakiLineEntry(4, 0, 2, 3));
      expect(a.hashCode, const MakiLineEntry(4, 0, 2, 3).hashCode);
      expect(a, isNot(const MakiLineEntry(5, 0, 2, 3)));
      expect(a.toString(), "4: 0:2:3");
      expect(const MakiVariableEntry(1, "x", null, false).isGlobal, isTrue);
      expect(const MakiVariableEntry(1, "x", "f", true).isGlobal, isFalse);
    });

    test("a script with an error has no table", () {
      final result = analyzeMaki(
        MakiMemorySources({"a.m": "System.onScriptLoaded() { x = 1; }"}),
        "a.m",
        debugInfo: true,
      );
      expect(result.debugInfo, isNull);
    });
  });
}

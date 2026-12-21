import "package:amped_maki/amped_maki.dart";
import "package:amped_wasabi/src/maki/maki_binary.dart";
import "package:amped_wasabi/src/maki/maki_vm.dart";
import "package:flutter_test/flutter_test.dart";

class _System extends MakiObject {
  @override
  String get makiClass => "system";
}

class _Plain extends MakiObject {
  _Plain(this.makiClass);

  @override
  final String makiClass;
}

const _header = '#include "lib/std.mi"\n';

({MakiVm vm, MakiScript script, MakiObject system, List<String> logged}) _load(
  String body, {
  String globals = "",
}) {
  final result = analyzeMaki(
    MakiMemorySources({"a.m": "$_header$globals\n$body"}),
    "a.m",
    debugInfo: true,
  );
  expect(result.ok, isTrue, reason: "${result.diagnostics}");
  final logged = <String>[];
  final vm = MakiVm(log: logged.add);
  final system = _System();
  final script = vm.load(MakiBinary.parse(result.binary!), system: system);
  script.debugInfo = result.debugInfo;
  return (vm: vm, script: script, system: system, logged: logged);
}

Object? _global(MakiScript script, String name) {
  final entry = script.debugInfo!.variables.firstWhere((v) => v.name == name);
  return script.variables[entry.index].value;
}

void main() {
  test("numbers, signs and increments of every type", () {
    final t = _load(
      "System.onScriptLoaded() {"
      " f = 1.5; f = -f; f++; i = 3; i = -i; i--; b = true; b++;"
      " s = \"1.5e1x\"; g = s; i2 = \"12abc\"; i3 = \"zzz\"; }",
      globals:
          "Global Float f; Global Float g; Global Int i; Global Int i2;"
          " Global Int i3; Global Boolean b; Global String s;",
    );
    t.vm.fire(t.system, "onscriptloaded");
    expect(t.logged, isEmpty);
    expect(_global(t.script, "f"), -0.5);
    expect(_global(t.script, "i"), -4);
    expect(_global(t.script, "b"), true);
    expect(_global(t.script, "g"), 15.0);
    expect(_global(t.script, "i2"), 12);
    expect(_global(t.script, "i3"), 0);
  });

  test("a string is true or false by its text", () {
    final t = _load(
      "System.onScriptLoaded() {"
      ' if ("true") { a = 1; } if ("T") { b = 1; } if ("false") { c = 1; }'
      ' if ("f") { d = 1; } if ("7") { e = 1; } if ("x") { h = 1; } }',
      globals:
          "Global Int a; Global Int b; Global Int c; Global Int d;"
          " Global Int e; Global Int h;",
    );
    t.vm.fire(t.system, "onscriptloaded");
    expect(
      [
        for (final n in ["a", "b", "c", "d", "e", "h"]) _global(t.script, n),
      ],
      [1, 1, 0, 0, 1, 0],
    );
  });

  test("bit operations, modulo and division", () {
    final t = _load(
      "System.onScriptLoaded() {"
      " a = 6 & 3; b = 6 | 3; c = 6 ^ 3; d = 1 << 4; e = 32 >> 2; h = ~0;"
      " m = 7 % 4; z = 5 / 0; n = !0; }",
      globals:
          "Global Int a; Global Int b; Global Int c; Global Int d;"
          " Global Int e; Global Int h; Global Int m; Global Int z;"
          " Global Int n;",
    );
    t.vm.fire(t.system, "onscriptloaded");
    expect(
      [
        for (final n in ["a", "b", "c", "d", "e", "h", "m", "z", "n"])
          _global(t.script, n),
      ],
      [2, 7, 5, 16, 8, -1, 3, 0, 1],
    );
    expect(t.logged.single, contains("division by zero"));
  });

  test("a modulo by zero is logged and stops the handler", () {
    final t = _load(
      "System.onScriptLoaded() { a = 1; a = 5 % z; a = 2; }",
      globals: "Global Int a; Global Int z;",
    );
    t.vm.fire(t.system, "onscriptloaded");
    expect(_global(t.script, "a"), 1);
    expect(t.logged.single, contains("Modulo by zero"));
    expect(t.logged.single, contains("MAKI error"));
  });

  test("a handler that never ends is stopped", () {
    final t = _load("System.onScriptLoaded() { while (1) { } }");
    t.vm.fire(t.system, "onscriptloaded");
    expect(t.logged.single, contains("runs too long"));
  });

  test("calls nothing handles are logged once, a null object too", () {
    final t = _load(
      "System.onScriptLoaded() { o.show(); o.show(); r = getClassName(); }",
      globals: "Global Group o; Global String r;",
    );
    t.vm.fire(t.system, "onscriptloaded");
    t.vm.fire(t.system, "onscriptloaded");
    expect(t.logged.where((l) => l.contains("null object")), hasLength(1));
    expect(_global(t.script, "r"), "System");
  });

  test("a native event call fires the event; objects know their kin", () {
    final t = _load(
      "System.onScriptLoaded() { a = 5; }",
      globals: "Global Int a;",
    );
    t.system.invoke(t.vm, "onscriptloaded", const []);
    expect(_global(t.script, "a"), 5);
    expect(t.system.invoke(t.vm, "getid", const []), "");
    expect(t.system.invoke(t.vm, "nosuchmember", const []), makiUnhandled);
    expect(t.system.isA("system"), isTrue);
    expect(_Plain("button").isA("guiobject"), isTrue);
    expect(_Plain("button").isA("timer"), isFalse);
    _Plain("timer").dispose();
    expect(MakiError("x").toString(), "MAKI error: x");
  });

  test("the trace hook sees each instruction", () {
    final t = _load(
      "System.onScriptLoaded() { a = 1; }",
      globals: "Global Int a;",
    );
    var count = 0;
    t.vm.trace = (script, ip, opcode, depth) => count++;
    expect(t.vm.trace, isNotNull);
    t.vm.fire(t.system, "onscriptloaded");
    expect(count, greaterThan(2));
    t.vm.trace = null;
    t.vm.fire(t.system, "onscriptloaded");
    expect(count, lessThan(100));
  });

  test("scripts add members to objects, and read none from nothing", () {
    final result = analyzeMaki(
      MakiMemorySources({
        "a.m":
            "$_header"
            "Class Group Widget;\nMember Int Widget.tag;\n"
            "Global Widget o; Global Widget none; Global Int r; Global Int q;\n"
            "Global String s; Global String s2; Global String s3;\n"
            "Global Boolean same; Global Boolean differ;\n"
            "System.onScriptLoaded() {"
            " o = new Group; o.tag = 5; r = o.tag; none.tag = 3;"
            " q = none.tag; s = 2.5; s2 = true; s3 = 7;"
            " same = (o == o); differ = (o != none); }",
      }),
      "a.m",
    );
    expect(result.ok, isTrue, reason: "${result.diagnostics}");
    final logged = <String>[];
    final vm = MakiVm(
      log: logged.add,
      instantiate: (c) => c == "group" ? _Plain("group") : null,
    );
    final system = _System();
    final script = vm.load(MakiBinary.parse(result.binary!), system: system);
    vm.fire(system, "onscriptloaded");
    expect(logged, isEmpty);
    String name(int i) => "$i";
    expect(name(script.variables.length), isNotEmpty);
    final values = [for (final v in script.variables) v.value];
    expect(values, containsAll([5, "2.5", "1", "7", true]));
  });

  group("a damaged script is stopped with a message", () {
    // Overwrites the start of the handler with [bytes] and runs it.
    List<String> run(List<int> bytes) {
      final t = _load(
        "System.onScriptLoaded() { a = 1; }",
        globals: "Global Int a;",
      );
      final address = t.script.binary.events.single.address;
      t.script.binary.code.setRange(address, address + bytes.length, bytes);
      t.vm.fire(t.system, "onscriptloaded");
      return t.logged;
    }

    List<int> op(int code, int operand) => [
      code,
      operand & 0xFF,
      (operand >> 8) & 0xFF,
      (operand >> 16) & 0xFF,
      (operand >> 24) & 0xFF,
    ];

    test("a variable that does not exist", () {
      expect(run(op(0x01, 999)).single, contains("Invalid variable 999"));
    });

    test("a jump out of the code", () {
      expect(run(op(0x12, 1 << 20)).single, contains("Jumped outside"));
    });

    test("an opcode nothing implements", () {
      expect(run([0xFE]).single, contains("0xfe not implemented"));
    });

    test("a pop from an empty stack", () {
      expect(run([0x02]).single, contains("Stack underflow"));
    });

    test("a function that does not exist", () {
      expect(run(op(0x18, 999)).single, contains("Invalid function 999"));
    });
  });
}

import "package:amped_maki/amped_maki.dart";
import "package:amped_wasabi/src/maki/maki_binary.dart";
import "package:amped_wasabi/src/maki/maki_debug_controller.dart";
import "package:amped_wasabi/src/maki/maki_debugger.dart";
import "package:amped_wasabi/src/maki/maki_vm.dart";
import "package:flutter_test/flutter_test.dart";

const _main = """
#include "lib/std.mi"
#include "inc.m"

Global Int total;
Global String label;

Int add(Int a, Int b) {
  Int sum;
  sum = a + b;
  return sum;
}

System.onScriptLoaded() {
  Int x;
  x = add(1, 2);
  total = twice(x);
  label = "done";
}
""";

const _inc = """
Int twice(Int n) {
  Int r;
  r = n * 2;
  return r;
}
""";

class _System extends MakiObject {
  @override
  String get makiClass => "system";
}

/// The line of the first line of [source] that contains [text].
int _line(String source, String text) =>
    source.split("\n").indexWhere((l) => l.contains(text)) + 1;

class _Fixture {
  _Fixture({bool debugInfo = true}) {
    final result = analyzeMaki(
      MakiMemorySources({"main.m": _main, "inc.m": _inc}),
      "main.m",
      debugInfo: true,
    );
    expect(result.ok, isTrue, reason: "${result.diagnostics}");
    system = _System();
    script = vm.load(
      MakiBinary.parse(result.binary!),
      system: system,
      name: "main",
    );
    if (debugInfo) script.debugInfo = result.debugInfo;
  }

  final MakiVm vm = MakiVm(log: (_) {});
  late final MakiObject system;
  late final MakiScript script;

  void load() => vm.fire(system, "onscriptloaded");

  Object? global(String name) {
    final entry = script.debugInfo!.variables.firstWhere(
      (v) => v.name == name,
    );
    return script.variables[entry.index].value;
  }
}

String _where(MakiDebugController c) {
  final s = c.state as MakiDebugPaused;
  return "${s.position!.file}:${s.position!.line} ${s.function}";
}

void main() {
  late _Fixture f;
  late MakiDebugController c;

  group("without a debugger", () {
    test("the script runs to its end", () {
      f = _Fixture();
      f.load();
      expect(f.global("total"), 6);
      expect(f.global("label"), "done");
      expect(f.vm.suspended, isNull);
      expect(f.vm.debugHook, isNull);
    });
  });

  group("with a debugger", () {
    setUp(() {
      f = _Fixture();
      c = MakiDebugController(f.vm);
    });
    tearDown(() => c.dispose());

    test("with no breakpoints the script runs to its end", () {
      f.load();
      expect(f.global("total"), 6);
      expect(c.state, isA<MakiDebugRunning>());
    });

    test("breaks on a line and inspects locals and globals", () {
      c.addBreakpoint("main.m", _line(_main, "sum = a + b"));
      f.load();
      expect(f.global("total"), 0, reason: "the handler is stopped");
      expect(c.state, isA<MakiDebugPaused>());
      expect(_where(c), "main.m:${_line(_main, "sum = a + b")} add");
      final stack = c.callStack();
      expect(
        [for (final s in stack) s.function],
        [
          "add",
          "System.onScriptLoaded",
        ],
      );
      expect(stack[1].position!.line, _line(_main, "x = add"));
      expect(
        [for (final v in c.locals()) "${v.name}:${v.type}=${v.value}"],
        ["a:Int=1", "b:Int=2", "sum:Int=0"],
      );
      expect(
        [for (final v in c.locals(frame: 1)) "${v.name}=${v.value}"],
        ["x=0"],
      );
      expect(
        [for (final v in c.globals()) "${v.name}=${v.value}"],
        containsAll(["total=0", 'label=""']),
      );
      c.stepOver();
      expect(c.callStack().first.position!.line, _line(_main, "return sum"));
      expect(c.watchValuesFor("sum"), "3");
    });

    test("resumes to the end", () {
      c.addBreakpoint("main.m", _line(_main, "sum = a + b"));
      f.load();
      c.resume();
      expect(c.state, isA<MakiDebugFinished>());
      expect(f.global("total"), 6);
      expect(f.global("label"), "done");
      expect(f.vm.suspended, isNull);
    });

    test("steps into a call, out of it, and over the next one", () {
      c.addBreakpoint("main.m", _line(_main, "x = add"));
      f.load();
      expect(
        _where(c),
        "main.m:${_line(_main, "x = add")} System.onScriptLoaded",
      );
      c.stepInto();
      expect((c.state as MakiDebugPaused).function, "add");
      c.stepInto();
      expect(_where(c), "main.m:${_line(_main, "sum = a + b")} add");
      c.stepOut();
      expect(
        _where(c),
        "main.m:${_line(_main, "total = twice")} System.onScriptLoaded",
      );
      expect(c.watchValuesFor("x"), "3");
      c.stepOver();
      // Over the call to twice, in the include: next stop is the next line.
      expect(
        _where(c),
        "main.m:${_line(_main, 'label = "done"')} System.onScriptLoaded",
      );
      expect(f.global("total"), 6);
      c.stepOver();
      c.stepOver();
      expect(c.state, isA<MakiDebugFinished>());
    });

    test("steps over a call without stopping inside it", () {
      c.addBreakpoint("main.m", _line(_main, "x = add"));
      f.load();
      c.stepOver();
      expect(
        _where(c),
        "main.m:${_line(_main, "total = twice")} System.onScriptLoaded",
      );
    });

    test("a breakpoint in an included file stops there", () {
      c.addBreakpoint("inc.m", _line(_inc, "r = n * 2"));
      f.load();
      expect(_where(c), "inc.m:${_line(_inc, "r = n * 2")} twice");
      expect(
        [for (final s in c.callStack()) s.function],
        [
          "twice",
          "System.onScriptLoaded",
        ],
      );
      expect(c.callStack().first.position!.file, "inc.m");
      expect(
        [for (final v in c.locals()) "${v.name}=${v.value}"],
        [
          "n=3",
          "r=0",
        ],
      );
      c.resume();
      expect(f.global("total"), 6);
    });

    test("a breakpoint on a line without code moves to the next one", () {
      c.addBreakpoint("main.m", _line(_main, "Int sum;"));
      f.load();
      expect(_where(c), "main.m:${_line(_main, "sum = a + b")} add");
    });

    test("watches a name: locals first, then globals, else null", () {
      c.addBreakpoint("main.m", _line(_main, "return sum"));
      c.addWatch("SUM");
      c.addWatch("label");
      c.addWatch("nothing");
      f.load();
      expect(c.watchValues(), {"SUM": "3", "label": '""', "nothing": null});
      // From the caller's frame, `sum` is no longer in reach.
      expect(c.watchValues(frame: 1)["SUM"], isNull);
    });

    test("pause stops at the first statement of the next handler", () {
      c.pause();
      f.load();
      expect(c.state, isA<MakiDebugPaused>());
      expect((c.state as MakiDebugPaused).reason, MakiPauseReason.request);
      expect(
        _where(c),
        "main.m:${_line(_main, "x = add")} System.onScriptLoaded",
      );
      c.resume();
      expect(f.global("total"), 6);
    });

    test("sends events in order", () {
      final seen = <String>[];
      c.events.listen((e) {
        seen.add(switch (e) {
          MakiDebugPausedEvent(:final state) =>
            "paused ${state.reason.name} ${state.position!.line}",
          MakiDebugResumedEvent() => "resumed",
          MakiDebugFinishedEvent() => "finished",
          MakiBreakpointsEvent(:final breakpoints) =>
            "breakpoints ${breakpoints.length}",
        });
      });
      c.toggleBreakpoint("main.m", _line(_main, "x = add"));
      f.load();
      c.stepOver();
      c.removeBreakpoint("main.m", _line(_main, "x = add"));
      c.resume();
      expect(seen, [
        "breakpoints 1",
        "paused breakpoint ${_line(_main, "x = add")}",
        "resumed",
        "paused step ${_line(_main, "total = twice")}",
        "breakpoints 0",
        "resumed",
        "finished",
      ]);
    });

    test("commands do nothing when nothing is stopped", () {
      c.resume();
      c.stepOver();
      expect(c.state, isA<MakiDebugRunning>());
      expect(c.callStack(), isEmpty);
      expect(c.locals(), isEmpty);
      expect(c.globals(), isEmpty);
    });

    test("another handler runs through while one is stopped", () {
      c.addBreakpoint("main.m", _line(_main, "x = add"));
      f.load();
      final first = c.callStack();
      f.load();
      // The second run ran to its end; the first is still where it was.
      expect(c.callStack().first.ip, first.first.ip);
      expect(f.global("total"), 6);
      c.resume();
      expect(c.state, isA<MakiDebugFinished>());
    });
  });

  group("without a line table", () {
    test("breakpoints cannot resolve and the script runs through", () {
      f = _Fixture(debugInfo: false);
      c = MakiDebugController(f.vm)..addBreakpoint("main.m", 9);
      f.load();
      expect(c.state, isA<MakiDebugRunning>());
      // Pause still stops, with nothing to name.
      c.pause();
      f.load();
      expect(c.state, isA<MakiDebugPaused>());
      expect((c.state as MakiDebugPaused).position, isNull);
      c.resume();
      c.dispose();
    });
  });
}

extension on MakiDebugController {
  String? watchValuesFor(String name) => debugger.watch(name);
}

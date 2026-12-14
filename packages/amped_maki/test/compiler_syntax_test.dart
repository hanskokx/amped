import "dart:io";

import "package:amped_maki/amped_maki.dart";
import "package:test/test.dart";

void main() {
  late Directory dir;
  setUp(() => dir = Directory.systemTemp.createTempSync("makic_syntax"));
  tearDown(() => dir.deleteSync(recursive: true));

  String write(String name, String source) {
    final file = File("${dir.path}/$name")
      ..createSync(recursive: true)
      ..writeAsStringSync(source);
    return file.path;
  }

  List<int> compile(String body, {String globals = ""}) => compileMaki(
    write("s.m", "$globals\nSystem.onScriptLoaded() {\n$body\n}\n"),
  );

  void fails(String body, Matcher message, {String globals = ""}) {
    expect(
      () => compile(body, globals: globals),
      throwsA(
        isA<MakiCompileError>().having((e) => e.message, "message", message),
      ),
    );
  }

  group("literals and globals", () {
    test("globals take literal initial values", () {
      final bytes = compile(
        "",
        globals: r"""
Global Int a = 5;
Global Int hex = 0x1F;
Global Int neg = -3;
Global Float f = 2.5;
Global Float nf = -0.5;
Global String s = "hi\tthere";
Global Int declaredTwice;
Global Int declaredTwice = 9;
""",
      );
      expect(bytes, isNotEmpty);
      // The initial values travel in the binary: a different one changes it.
      final other = compile("", globals: "Global Int a = 6;");
      expect(bytes, isNot(other));
    });

    test("a literal is required after =", () {
      fails(
        "",
        contains("literal"),
        globals: "Global Int a = b;",
      );
    });

    test("negative and hex numbers in expressions", () {
      final bytes = compile("""
  Int a = -4;
  Int b = 0xFF;
  Float c = -1.5;
  Int d = -a;
  Int e = ~b;
  Int f = !a;
""");
      expect(bytes, isNotEmpty);
    });
  });

  group("statements", () {
    test("if, else, while, for, break, continue, return", () {
      final bytes = compile("""
  Int i = 0;
  Int total = 0;
  while (i < 10) {
    i++;
    if (i == 2) { continue; }
    if (i > 8) { break; } else { total += i; }
  }
  for (i = 0; i < 3; i++) { total += 1; }
  for (;;) { break; }
  Int j;
  for (j = 0; ; j++) { if (j > 2) { break; } }
  ;
  { total = 1; }
  return;
""");
      expect(bytes, isNotEmpty);
    });

    test("an event handler may answer with a value", () {
      final bytes = compileMaki(
        write("r.m", """
Global Timer t;
System.onScriptLoaded() { t = new Timer; }
t.onTimer() { return 1; }
System.onScriptUnloading() { return; }
"""),
      );
      expect(bytes, isNotEmpty);
    });

    test("a function returns what it declares", () {
      final bytes = compileMaki(
        write("f.m", """
Function Int twice(Int x);
Function noReturn(Int x);
Int twice(Int x) { return x * 2; }
Int bare() { return; }
noReturn(Int x) { x = x + 1; }
System.onScriptLoaded() { Int y = twice(3); noReturn(y); }
"""),
      );
      expect(bytes, isNotEmpty);
    });

    test("complete, delete and assignments inside conditions", () {
      final bytes = compile("""
  Timer t = new Timer;
  Int a;
  Int b;
  if (a == 0 && b = 3) { complete; }
  delete t;
""");
      expect(bytes, isNotEmpty);
    });

    test("break and continue need a loop", () {
      fails("break;", contains("break outside a loop"));
      fails("continue;", contains("continue outside a loop"));
    });
  });

  group("expressions", () {
    test("operators of every precedence compile", () {
      final bytes = compile("""
  Int a = 1;
  Int b = 2;
  Int c = a + b * 3 - 4 / 2 % 3;
  Int d = (a | b) & 3 ^ 1;
  Int e = a << 2 >> 1;
  Boolean f = a < b || a <= b && a > b;
  Boolean g = a >= b || a == b || a != b;
  Float h = 1.5 * 2.0 + 0.25;
  String s = "a" + "b" + integertostring(a);
  a++; b--; a += 2; b -= 1; a *= 2; b /= 1;
  Boolean n = !f;
  Boolean z = null == null;
  Boolean t = true && false;
""");
      expect(bytes, isNotEmpty);
    });

    test("members of a script's own classes and system calls", () {
      final bytes = compile("""
  Timer t = new Timer;
  t.setDelay(100);
  Int d = t.getDelay();
  Layout l = getContainer("main").getLayout("normal");
  Text x = l.findObject("a");
  x.setText("hi " + integertostring(d));
""");
      expect(bytes, isNotEmpty);
    });

    test("unknown things are reported", () {
      fails("Int a = nothing;", contains("nothing"));
      fails("Int a = new Nothing;", contains("unknown class Nothing"));
      fails("Timer t = new Timer; t.nope();", contains("nope"));
      fails("Int a = ;", contains("unexpected"));
      fails("Unknown a;", contains("not declared"));
    });
  });

  group("source text", () {
    test("comments, line continuation and strings", () {
      final bytes = compile("""
  // a line comment
  /* a block
     comment */
  String s = "has // not a comment";
  Int a = 1; /* trailing */
""");
      expect(bytes, isNotEmpty);
    });

    test("an unterminated comment or string is an error", () {
      expect(
        () => compile("/* never closed"),
        throwsA(isA<MakiCompileError>()),
      );
      expect(
        () => compile('String s = "never closed;'),
        throwsA(isA<MakiCompileError>()),
      );
    });

    test("conditional directives and defines", () {
      write("h.mi", "#define VALUE 7\n#define TWICE(x) x\n");
      final bytes = compileMaki(
        write("d.m", """
#include "h.mi"
#ifdef VALUE
Global Int a = VALUE;
#else
Global Int a = 1;
#endif
#ifndef VALUE
#error not reached
#endif
System.onScriptLoaded() { }
"""),
      );
      expect(bytes, isNotEmpty);
      expect(
        () => compileMaki(write("e.m", "#error stop here\n")),
        throwsA(
          isA<MakiCompileError>().having(
            (e) => e.toString(),
            "text",
            contains("stop here"),
          ),
        ),
      );
      expect(
        () => compileMaki("${dir.path}/missing.m"),
        throwsA(anything),
      );
      expect(
        () => compileMaki(write("g.m", '#include "absent.mi"\n')),
        throwsA(isA<MakiCompileError>()),
      );
    });
  });
}

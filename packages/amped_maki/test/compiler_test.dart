import "dart:convert";
import "dart:io";

import "package:amped_maki/amped_maki.dart";
import "package:test/test.dart";

void main() {
  late Directory dir;
  setUp(() => dir = Directory.systemTemp.createTempSync("makic"));
  tearDown(() => dir.deleteSync(recursive: true));

  String write(String name, String source) {
    final file = File("${dir.path}/$name")
      ..createSync(recursive: true)
      ..writeAsStringSync(source);
    return file.path;
  }

  test("compiles a script to a MAKI binary", () {
    final bytes = compileMaki(
      write("a.m", """
Global Timer ticker;
System.onScriptLoaded() {
  ticker = new Timer;
  ticker.setDelay(250);
}
ticker.onTimer() { ticker.stop(); }
"""),
    );
    // The magic, then the format version.
    expect(bytes.sublist(0, 5), [0x46, 0x47, 3, 4, 0x17]);
    expect(bytes.length, greaterThan(100));
  });

  test("includes and defines are resolved", () {
    write("lib.mi", "#define SPEED 5\n");
    final a = compileMaki(
      write("b.m", """
#include "lib.mi"
Global Timer t;
System.onScriptLoaded() { t = new Timer; t.setDelay(SPEED); }
"""),
    );
    final b = compileMaki(
      write("c.m", """
Global Timer t;
System.onScriptLoaded() { t = new Timer; t.setDelay(5); }
"""),
    );
    expect(a, b);
  });

  test("reports where a mistake is", () {
    expect(
      () => compileMaki(write("d.m", "System.onScriptLoaded() { nothing(); }")),
      throwsA(
        isA<MakiCompileError>().having(
          (e) => e.message,
          "message",
          allOf(contains("d.m:1"), contains("unknown function nothing")),
        ),
      ),
    );
  });

  group("stock script constructs", () {
    test("headers: extern lines, GUIDs, directives and aliases are read", () {
      write("lib/std.mi", r"""
#ifndef __STD_MI
#define __STD_MI
#define deprecated //
extern class @{D6F50F64-93FA-49b7-93F1-BA66EFAE3E98}@ Object _predecl System;
extern class @{403ABCC0-6F22-4bd6-8BA4-10C829932547}@ Object &WindowHolder;
extern System.onScriptLoaded();
deprecated extern Int System.getVolume();
define Component WindowHolder
.CODE
Function Int versionCheck();
Int versionCheck() { return 1; }
.STACKPROT
#endif
""");
      final bytes = compileMaki(
        write("e.m", """
#include <lib/std.mi>
Global Component c;
System.onScriptLoaded() { }
"""),
        includeDirectories: [dir.path],
      );
      expect(bytes.length, greaterThan(50));
    });

    test("included is defined inside an include only", () {
      write("only.m", "#ifndef included\n#error include me\n#endif\n");
      expect(
        compileMaki(
          write("f.m", """
#include "only.m"
System.onScriptLoaded() { }
"""),
        ),
        isNotEmpty,
      );
      expect(
        () => compileMaki("${dir.path}/only.m"),
        throwsA(isA<MakiCompileError>()),
      );
    });

    test("for can declare, assignments chain, handlers call their object", () {
      expect(
        compileMaki(
          write("h.m", """
Global Timer t;
Global Int total, other;
System.onScriptLoaded() {
  t = new Timer;
  for (int i = 0; i < 3; i++) { total += i; }
  int x = other = total + 1;
  if (x = 2) { total = x; }
}
t.onTimer() { stop(); }
"""),
        ),
        isNotEmpty,
      );
    });

    test("a declaration's parameter names are visible to the script", () {
      expect(
        compileMaki(
          write("i.m", """
Function setTabs(int state);
System.onScriptLoaded() { setTabs(1); }
setTabs(int state) { }
System.onScriptUnloading() { if (state == 1) { setTabs(0); } }
"""),
        ),
        isNotEmpty,
      );
    });

    test("predeclared singletons need no declaration", () {
      write("lib/std.mi", """
extern class @{D6F50F64-93FA-49b7-93F1-BA66EFAE3E98}@ Object _predecl System;
extern class @{B2AD3F2B-31ED-4e31-BC6D-E9951CD555BB}@ Object _predecl WinampConfig;
extern System.onScriptLoaded();
extern Object WinampConfig.getGroup(String guid);
""");
      expect(
        compileMaki(
          write("j.m", """
#include <lib/std.mi>
System.onScriptLoaded() { WinampConfig.getGroup("x"); }
"""),
          includeDirectories: [dir.path],
        ),
        isNotEmpty,
      );
    });

    test("the headers define the API: new members need no compiler change", () {
      write("lib/std.mi", """
extern class @{D6F50F64-93FA-49b7-93F1-BA66EFAE3E98}@ Object _predecl System;
extern class @{5D0C5BB6-7DE1-4b1f-A70F-8D1659941941}@ Object &Timer;
extern System.onScriptLoaded();
extern Timer.setDelay(Int ms);
extern Timer.setJitter(Int a, Int b);
extern Int System.invented(String what);
""");
      final bytes = compileMaki(
        write("k.m", """
#include <lib/std.mi>
Global Timer t;
System.onScriptLoaded() {
  t = new Timer;
  t.setJitter(1, 2);
  invented("x");
}
"""),
        includeDirectories: [dir.path],
      );
      expect(bytes, isNotEmpty);
      // setJitter exists in no built-in table.
      expect(utf8.decode(bytes, allowMalformed: true), contains("setjitter"));
    });

    test("the headers' parameter lists are the ones enforced", () {
      write("lib/std.mi", """
extern class @{D6F50F64-93FA-49b7-93F1-BA66EFAE3E98}@ Object _predecl System;
extern System.onScriptLoaded();
extern Int System.getVolume(String surprise);
""");
      expect(
        () => compileMaki(
          write("l.m", """
#include <lib/std.mi>
System.onScriptLoaded() { getVolume(); }
"""),
          includeDirectories: [dir.path],
        ),
        throwsA(
          isA<MakiCompileError>().having(
            (e) => e.message,
            "message",
            contains("getVolume takes 1 arguments"),
          ),
        ),
      );
    });

    test("a script that includes no header uses the built-in table", () {
      expect(
        compileMaki(
          write("m.m", "System.onScriptLoaded() { getVolume(); }"),
        ),
        isNotEmpty,
      );
    });

    test("<lib/std.mi> needs no file or flag: the headers are built in", () {
      final bytes = compileMaki(
        write("n.m", """
#include <lib/std.mi>
Global Timer t;
System.onScriptLoaded() {
  t = new Timer;
  if (getStatus() == STATUS_PLAYING) { t.setDelay(5); }
}
"""),
      );
      expect(bytes, isNotEmpty);
    });

    test("a header given with -I replaces the built-in one", () {
      write("lib/std.mi", """
extern class @{D6F50F64-93FA-49b7-93F1-BA66EFAE3E98}@ Object _predecl System;
extern System.onScriptLoaded();
extern Int System.brandNewCall(String s);
""");
      final bytes = compileMaki(
        write("o.m", """
#include <lib/std.mi>
System.onScriptLoaded() { brandNewCall("x"); }
"""),
        includeDirectories: [dir.path],
      );
      expect(
        utf8.decode(bytes, allowMalformed: true),
        contains("brandnewcall"),
      );
    });

    test("an include is found next to the file that includes it", () {
      write("skin/scripts/guids.m", "#define SPEED 7\n");
      write("skin/scripts/sub/init.m", """
#include "../guids.m"
""");
      expect(
        compileMaki(
          write("skin/scripts/main.m", """
#include "sub/init.m"
Global Timer t;
System.onScriptLoaded() { t = new Timer; t.setDelay(SPEED); }
"""),
        ),
        isNotEmpty,
      );
    });

    test("members the runtime does not name are reported as warnings", () {
      write("lib/std.mi", """
extern class @{D6F50F64-93FA-49b7-93F1-BA66EFAE3E98}@ Object _predecl System;
extern class @{5D0C5BB6-7DE1-4b1f-A70F-8D1659941941}@ Object &Timer;
extern System.onScriptLoaded();
extern Timer.start();
extern Timer.zzNotARealMember();
""");
      final warnings = <String>[];
      compileMaki(
        write("w.m", """
#include <lib/std.mi>
Global Timer t;
System.onScriptLoaded() { t = new Timer; t.start(); t.zzNotARealMember(); }
"""),
        includeDirectories: [dir.path],
        onWarning: warnings.add,
      );
      expect(warnings, hasLength(1));
      expect(
        warnings.single,
        allOf(contains("Timer.zzNotARealMember"), contains("do nothing")),
      );
    });

    test("Member variables compile (of a class, or of one variable)", () {
      expect(
        compileMaki(
          write("p.m", """
#include <lib/std.mi>
Class Group Widget;
Member int Widget.count;
Member string Widget.tag;
Global Widget w;
Global Layer image;
Member int image.height;
System.onScriptLoaded() {
  w = getScriptGroup();
  w.count = 5;
  w.count += 2;
  w.count++;
  w.tag = "x" + integerToString(w.count);
  image.height = w.count;
}
"""),
        ),
        isNotEmpty,
      );
    });

    test("a define applies only from where it is written", () {
      expect(
        compileMaki(
          write("x1.m", """
Global Int early, kept;
#define early //
System.onScriptLoaded() { kept = 1; }
"""),
        ),
        isNotEmpty,
      );
    });

    test("an undef ends a define", () {
      expect(
        compileMaki(
          write("x2.m", """
#define LIMIT 5
Global Int a;
System.onScriptLoaded() { a = LIMIT; }
#undef LIMIT
Global Int LIMIT;
System.onScriptUnloading() { LIMIT = a; }
"""),
        ),
        isNotEmpty,
      );
    });

    test("directives inside a block comment are ignored", () {
      final plain = compileMaki(
        write("x3.m", """
Global Int a;
System.onScriptLoaded() { a = 1; }
"""),
      );
      final commented = compileMaki(
        write("x4.m", """
Global Int a;
/*
#define a //
#include "no_such_file.m"
#error not this one
*/
System.onScriptLoaded() { a = 1; } // not a comment opener: /*
Global String glob;
System.onScriptUnloading() { glob = "*.* /*"; }
"""),
      );
      expect(commented.length, greaterThan(plain.length));
    });

    test("a comment opener in a string or a line comment opens nothing", () {
      expect(
        () => compileMaki(
          write("x5.m", """
Global String s; // /*
System.onScriptLoaded() { s = "/*"; }
#error still read
"""),
        ),
        throwsA(
          isA<MakiCompileError>().having(
            (e) => e.message,
            "message",
            contains("still read"),
          ),
        ),
      );
    });

    test("## joins names, expanding the defines among them", () {
      write("part.m", """
Global Int _##NAME##Pos, NAME##Count;
Function _##NAME##Reset();
_##NAME##Reset() { _##NAME##Pos = 0; NAME##Count = 0; }
""");
      final pasted = compileMaki(
        write("y1.m", """
#define OUTER Seek
#define NAME OUTER
#include "part.m"
System.onScriptLoaded() { _SeekReset(); _##NAME##Pos = SeekCount; }
"""),
      );
      final written = compileMaki(
        write("y2.m", """
Global Int _SeekPos, SeekCount;
Function _SeekReset();
_SeekReset() { _SeekPos = 0; SeekCount = 0; }
System.onScriptLoaded() { _SeekReset(); _SeekPos = SeekCount; }
"""),
      );
      expect(pasted, written);
    });

    test("private.mi declares the call that sets up its object", () {
      expect(
        compileMaki(
          write("y3.m", """
#include <lib/std.mi>
#include <lib/private.mi>
System.onScriptLoaded() {
  initWaPrivateCalls();
  WaPrivateCall.updateLinks("1", "2");
}
"""),
        ),
        isNotEmpty,
      );
    });

    test("a template of ## names can be included once per name", () {
      write("template.m", """
Global Int _##NAME##Count;
Function _##NAME##Init();
_##NAME##Init() { _##NAME##Count = 1; }
""");
      expect(
        compileMaki(
          write("z1.m", """
#define NAME Play
#include "template.m"
#define NAME Stop
#include "template.m"
System.onScriptLoaded() { _PlayInit(); _StopInit(); }
"""),
        ),
        isNotEmpty,
      );
    });

    test("a template that includes itself is read once", () {
      write("loop.m", """
#include "loop.m"
Global Int _##NAME##Count;
""");
      expect(
        compileMaki(
          write("z2.m", """
#define NAME Play
#include "loop.m"
System.onScriptLoaded() { _PlayCount = 1; }
"""),
        ),
        isNotEmpty,
      );
    });

    test("a function with no type returns what its body returns", () {
      final untyped = compileMaki(
        write("z3.m", """
Function twice(int n);
Global Int total;
System.onScriptLoaded() { total = twice(2); twice(3); }
twice(int n) { return n * 2; }
"""),
      );
      final typed = compileMaki(
        write("z4.m", """
Function Int twice(int n);
Global Int total;
System.onScriptLoaded() { total = twice(2); twice(3); }
Int twice(int n) { return n * 2; }
"""),
      );
      expect(untyped, typed);
    });

    test("a void function cannot return a value", () {
      expect(
        () => compileMaki(
          write("z5.m", """
void nothing() { return 1; }
System.onScriptLoaded() { nothing(); }
"""),
        ),
        throwsA(
          isA<MakiCompileError>().having(
            (e) => e.message,
            "message",
            contains("returns nothing"),
          ),
        ),
      );
    });

    test("a define whose body is // switches off the rest of the line", () {
      final on = compileMaki(
        write("q1.m", """
#define Trace //
Global Int x;
System.onScriptLoaded() {
  Trace this is not code (;
  x = 1;
}
"""),
      );
      expect(on, isNotEmpty);
    });

    test("a bare include, a stub overridden, a global declared twice", () {
      write("stub.m", """
Function Int onMessage(int m);
int onMessage(int m) {}
Global Int shared;
""");
      expect(
        compileMaki(
          write("r.m", """
#include stub.m
Global Int shared;
onMessage(int m) { return 1; }
System.onScriptLoaded() { shared = onMessage(2); }
"""),
        ),
        isNotEmpty,
      );
    });

    test("a class used as a value is the object a handler runs for", () {
      expect(
        compileMaki(
          write("s.m", """
Class Button Latch;
Global Latch a;
Global Button held;
Latch.onLeftButtonDown(int x, int y) { held = Latch; }
"""),
        ),
        isNotEmpty,
      );
    });

    test("an assignment inside a condition", () {
      expect(
        compileMaki(
          write("u.m", """
Global String s;
Global Int ok;
System.onScriptLoaded() { if (ok && s = "a" != "") { ok = 0; } }
"""),
        ),
        isNotEmpty,
      );
    });

    test("a backslash before an ordinary character stays in a string", () {
      final bytes = compileMaki(
        write("v.m", r"""
Global String path;
System.onScriptLoaded() { path = "\..\..\Plugins\x" + "\\engine" + "a\nb"; }
"""),
      );
      final text = latin1.decode(bytes);
      // `\.` keeps its backslash, `\\` is one backslash, `\n` is a newline.
      expect(text, contains(r"\..\..\Plugins\x"));
      expect(text, contains(r"\engine"));
      expect(text, contains("a\nb"));
    });

    test("ClassicProFile.mi is built in, found by its file name", () {
      expect(
        compileMaki(
          write("deep/er/x.m", """
#include <lib/std.mi>
#include "../../lib/ClassicProFile.mi"
System.onScriptLoaded() {
  ClassicProFile.exploreFile("a");
  List found = new List;
  Int error = ClassicProFile.findFiles("a", "*.*", found);
}
"""),
        ),
        isNotEmpty,
      );
      expect(
        makiClasses["classicprofile"]!.guid,
        "9d822ff4-9f86-4c7a-8ceb-3c02fe20d5a5",
      );
    });

    test("scripts/x.mi from inside scripts/ is found in the folder above", () {
      write("skin2/scripts/helper.mi", "#define SPEED 3\n");
      write("skin2/scripts/sub/deep.mi", "#define DEEP 4\n");
      // From a script in scripts/, and from one in a folder below it.
      for (final from in ["skin2/scripts/a.m", "skin2/scripts/sub/b.m"]) {
        expect(
          compileMaki(
            write(from, """
#include <scripts/helper.mi>
Global Timer t;
System.onScriptLoaded() { t = new Timer; t.setDelay(SPEED); }
"""),
          ),
          isNotEmpty,
          reason: from,
        );
      }
    });

    test("the folder name has to match: nothing is searched for above", () {
      write("skin3/elsewhere/helper.mi", "#define SPEED 3\n");
      expect(
        () => compileMaki(
          write("skin3/scripts/a.m", """
#include <elsewhere/helper.mi>
System.onScriptLoaded() { }
"""),
        ),
        throwsA(isA<MakiCompileError>()),
      );
    });
  });
}

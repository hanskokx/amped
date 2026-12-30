// The first resolution reads the whole SDK, which a busy machine can take
// more than the default 30 seconds over.
@Timeout(Duration(minutes: 3))
library;

import "package:flutter_test/flutter_test.dart";

import "../../tool/ci/code_rules/unresolved_code.dart";
import "unused_code_fixture.dart";

void main() {
  group("unused-declaration", () {
    test("a method that nothing calls is found", () async {
      const code = "class A {\n  void used() {}\n  void unused() {}\n}";
      expect(await unusedIn(code, use: "void main() => A().used();"), [
        "void unused() {}",
      ]);
    });

    test("every kind of declaration is found, private ones too", () async {
      const code =
          "class A {}\nmixin M {}\nenum E { a }\nextension X on int {}\n"
          "extension type T(int i) {}\ntypedef F = void Function();\n"
          "void f() {}\nfinal int v = 1;\nint get g => 1;\nclass _P {}";
      expect(await unusedIn(code), code.split("\n"));
    });

    test("every kind of member is found", () async {
      const code =
          "class A {\n"
          "  A();\n"
          "  A.named();\n"
          "  int field = 1;\n"
          "  static const int constant = 1;\n"
          "  int get getter => 1;\n"
          "  set setter(int value) {}\n"
          "  A operator +(A other) => this;\n"
          "}\n"
          "enum E {\n"
          "  a,\n"
          "  b,\n"
          "}";
      final found = await unusedIn(
        code,
        use: "void main() => print((A(), E.a));",
      );
      expect(found, [
        "A.named();",
        "int field = 1;",
        "static const int constant = 1;",
        "int get getter => 1;",
        "set setter(int value) {}",
        "A operator +(A other) => this;",
        "b,",
      ]);
    });

    test("the members of an unused type are not found besides", () async {
      expect(await unusedIn("class A {\n  void a() {}\n}"), ["class A {"]);
    });

    test("a use of any kind counts", () async {
      const code =
          "class A {\n"
          "  const A.named(this.field);\n"
          "  final int field;\n"
          "  A operator +(A other) => this;\n"
          "  int operator [](int i) => i;\n"
          "  set setter(int value) {}\n"
          "  void call() {}\n"
          "  void tornOff() {}\n"
          "}\n"
          "extension X on int {\n"
          "  int get twice => this * 2;\n"
          "}\n"
          "typedef F = void Function();\n"
          "enum E {\n"
          "  a,\n"
          "}";
      const use =
          "void main() {\n"
          "  F f = A.named(1).tornOff;\n"
          "  A a = .named(2);\n"
          "  a += a;\n"
          "  a.setter = a[1].twice;\n"
          "  a();\n"
          "  if (a case A(:final field)) print((f, field));\n"
          "  E e = .a;\n"
          "  print(e);\n"
          "}";
      expect(await unusedIn(code, use: use), isEmpty);
    });

    test("one used from the app, a tool or the website is not found", () async {
      for (final path in [
        "lib/main.dart",
        "tool/a.dart",
        "website/lib/a.dart",
      ]) {
        final files = {
          path: 'import "package:one/one.dart";\nvoid main() => f();',
        };
        expect(await unusedIn("void f() {}", files: files), isEmpty);
      }
    });

    test("one used only by a test is found, unless it is marked", () async {
      const files = {
        "$one/test/a_test.dart": 'import "package:one/one.dart";\nvoid main() { f(); g(); A().a(); }',
      };
      const code =
          "void f() {}\n"
          "@visibleForTesting\nvoid g() {}\n"
          "class A {\n  @visibleForTesting\n  void a() {}\n}";
      expect(await unusedIn(code, files: files), ["void f() {}", "class A {"]);
      expect(
        await unusedIn(code, files: files, use: "void main() => print(A());"),
        ["void f() {}"],
      );
    });

    test("a folder of code may be called windows or test", () async {
      const files = {
        "$two/lib/src/windows/a.dart":
            'import "package:one/one.dart";\nvoid a() => f();',
        "$two/lib/src/test/b.dart":
            'import "package:one/one.dart";\nvoid b() => g();',
      };
      expect(
        await unusedIn("void f() {}\nvoid g() {}", files: files),
        isEmpty,
      );
    });

    test("the website counts without its dependencies", () async {
      const code = "class A {\n  void a() {}\n  void b() {}\n  void c() {}\n}";
      const files = {
        "website/pubspec.yaml": "name: website\n",
        "website/lib/a.dart":
            'import "package:one/one.dart";\n'
            'import "package:jaspr/jaspr.dart";\n'
            "void main() { A().a(); render((x) => x.b()); c(); }",
      };
      expect(await unusedIn(code, files: files), ["void c() {}"]);
    });

    test("an entry point is not found, nor what it uses", () async {
      const code =
          "void main() => a();\nvoid a() {}\n"
          "@pragma('vm:entry-point')\nvoid b() => c();\nvoid c() {}\n"
          "class A {\n  @pragma('vm:entry-point')\n  static void d() {}\n}";
      expect(await unusedIn(code), isEmpty);
    });

    test("an export, a show and a comment are no use", () async {
      const files = {
        "$one/lib/one.dart": 'export "src/code.dart" show f;\n',
        "$two/lib/b.dart":
            'import "package:one/one.dart" show f;\n/// See [f].\nvoid b() {}',
      };
      expect(await unusedIn("void f() {}", files: files), ["void f() {}"]);
    });

    test("one used only by itself or by unused code is found", () async {
      const code =
          "void f() => f();\nvoid g() => h();\nvoid h() {}\n"
          "class W {\n  S make() => S();\n}\nclass S {\n  W? w;\n}";
      expect(await unusedIn(code), [
        "void f() => f();",
        "void g() => h();",
        "void h() {}",
        "class W {",
        "class S {",
      ]);
    });

    test("an allowance lets one through, and what it uses", () async {
      const code =
          "// code-rules: allowed (kept for the next release)\n"
          "void f() => g();\nvoid g() {}";
      expect(await unusedIn(code), isEmpty);
    });

    test("a field that is only given a value is found", () async {
      const code = "class A {\n  A(this.a);\n  final int a;\n}";
      expect(await unusedIn(code, use: "void main() => print(A(1));"), [
        "final int a;",
      ]);
    });

    test(
      "a private constructor that keeps a class from being made is not",
      () async {
        const code = "class A {\n  A._();\n  static void a() {}\n}";
        expect(await unusedIn(code, use: "void main() => A.a();"), isEmpty);
      },
    );

    test("a constructor that a subclass calls unseen is not found", () async {
      const code =
          "class A {\n  A();\n}\nclass B extends A {}\n"
          "class C extends A {\n  C();\n}";
      expect(
        await unusedIn(code, use: "void main() => print((B(), C()));"),
        isEmpty,
      );
    });

    test("the values of an enum use them all", () async {
      const code = "enum E {\n  a,\n  b,\n}";
      expect(
        await unusedIn(code, use: "void main() => print(E.values);"),
        isEmpty,
      );
    });

    test("what jsonEncode and native code read is not found", () async {
      const files = {
        "$one/lib/src/native.dart":
            'import "dart:ffi";\nfinal class S extends Struct {\n'
            "  @Int32()\n  external int a;\n}",
        "$two/lib/b.dart":
            'import "package:one/src/native.dart";\nvoid b(S s) => print(s);',
      };
      const code = "class A {\n  Object toJson() => 1;\n}";
      expect(
        await unusedIn(code, use: "void main() => print(A());", files: files),
        isEmpty,
      );
    });

    test("a member called on a dynamic value is not found", () async {
      const code = "class A {\n  void a() {}\n  int b = 1;\n}";
      const use = "void main() { dynamic a = A(); a.a(); print(a.b); }";
      expect(await unusedIn(code, use: use), isEmpty);
    });

    test("one behind a conditional import is not found", () async {
      const files = {
        "$one/lib/src/web.dart": "void f() {}\nvoid g() {}",
        "$two/lib/b.dart":
            'import "package:one/src/code.dart"\n'
            '    if (dart.library.js_interop) "package:one/src/web.dart";\n'
            "void b() => f();",
      };
      expect(await unusedIn("void f() {}", files: files), [
        "$one/lib/src/web.dart:2: unused-declaration",
      ]);
    });
  });

  group("an override", () {
    test("of what the workspace does not own is not found", () async {
      const code =
          "class A extends Outside {\n  @override\n  void outside() => f();\n"
          "  @override\n  String toString() => '';\n}\nvoid f() {}";
      expect(await unusedIn(code, use: "void main() => print(A());"), isEmpty);
    });

    test("is used when what it overrides is, and what it uses too", () async {
      const code =
          "abstract class I {\n  void a();\n}\n"
          "class A implements I {\n  @override\n  void a() => f();\n}\nvoid f() {}";
      const use = "void main() { I i = A(); i.a(); }";
      expect(await unusedIn(code, use: use), isEmpty);
      expect(await unusedIn(code, use: "void main() => A().a();"), isEmpty);
    });

    test("nobody calls is found at what it overrides", () async {
      const code =
          "abstract class I {\n  void a();\n}\n"
          "class A implements I {\n  @override\n  void a() {}\n}";
      const use = "void main() { I i = A(); print(i); }";
      expect(await unusedIn(code, use: use), ["void a();"]);
    });

    test("in code not converted does not use what it overrides", () async {
      const code = "abstract class I {\n  void a();\n  void b();\n}";
      const use =
          "class A implements I { void a() {} void b() {} }\n"
          "void main() { I i = A(); i.a(); }";
      expect(await unusedIn(code, use: use), ["void b();"]);
    });

    test("may come from a mixin or a superclass", () async {
      const code =
          "abstract class I {\n  void a();\n  void b();\n}\n"
          "mixin M {\n  void a() {}\n}\n"
          "class B {\n  void b() {}\n}\n"
          "class C extends B with M implements I {}";
      const use = "void main() { I i = C(); i.a(); i.b(); }";
      expect(await unusedIn(code, use: use), isEmpty);
    });
  });

  group("generated code", () {
    const generated = {
      "$one/lib/src/code.mapper.dart":
          "part of 'code.dart';\n"
          "mixin AMappable {\n  static int _\$a(A v) => v.a;\n"
          "  void copy() => _\$a(this as A);\n}",
    };
    const code =
        "part 'code.mapper.dart';\nclass A with AMappable {\n  int a = 1;\n}";

    test("uses what it reads, and is not found itself", () async {
      expect(
        await unusedIn(
          code,
          // `copy` is what mapped code calls.
          use: "void main() => A().copy();",
          files: generated,
        ),
        isEmpty,
      );
    });

    test("does not keep the type it is made for", () async {
      expect(await unusedIn(code, files: generated), [
        "class A with AMappable {",
      ]);
    });
  });

  group("unused-file", () {
    test("a file that nothing imports is found, once", () async {
      const files = {
        "$one/lib/src/alone.dart": "void f() {}",
        "$one/test/a_test.dart":
            'import "package:one/src/alone.dart";\nvoid main() => f();',
      };
      expect(await unusedIn("", files: files), [
        "$one/lib/src/alone.dart:1: unused-file",
      ]);
    });

    test("a command, a build hook and a part are not found", () async {
      const files = {
        "$one/bin/a.dart": "void main() {}",
        "$one/hook/build.dart": "void main() {}",
        "$one/lib/src/part.dart": "part of 'code.dart';",
      };
      expect(await unusedIn("part 'part.dart';", files: files), isEmpty);
    });

    test("a builder that build.yaml names is not found", () async {
      const files = {
        "$one/lib/builder.dart": "Object make(Object o) => o;",
        "$one/build.yaml":
            'builders:\n  a:\n    import: "package:one/builder.dart"\n'
            '    builder_factories: ["make"]\n',
      };
      expect(await unusedIn("", files: files), isEmpty);
    });
  });

  group("unused-dependency", () {
    Future<List<String>> unused(
      String pubspec, [
      Map<String, String> files = const {},
    ]) => unusedIn("", files: {"$one/pubspec.yaml": pubspec, ...files});

    test("one that nothing imports is found", () async {
      expect(
        await unused(
          "dependencies:\n  meta: ^1.0.0\n  path:\n    path: ../path\n",
        ),
        ["$one/pubspec.yaml:3: unused-dependency"],
      );
    });

    test("one that only a test imports is a dev dependency", () async {
      const files = {
        "$one/test/a_test.dart": 'import "package:path/path.dart";\n',
      };
      expect(await unused("dependencies:\n  path: ^1.0.0\n", files), [
        "$one/pubspec.yaml:2: unused-dependency",
      ]);
      expect(
        await unused("dev_dependencies:\n  path: ^1.0.0\n", files),
        isEmpty,
      );
    });

    test("a dev dependency that nothing imports or runs is found", () async {
      const files = {
        "$one/analysis_options.yaml": "include: package:lints/core.yaml\n",
      };
      expect(
        await unused(
          "dev_dependencies:\n  path: ^1.0.0\n  lints: ^1.0.0\n"
          "  build_runner: ^2.0.0\n",
          files,
        ),
        ["$one/pubspec.yaml:2: unused-dependency"],
      );
    });

    test("one whose assets are read, or that is allowed, is not", () async {
      const files = {
        "$two/lib/b.dart":
            'import "package:one/src/b.dart";\nvoid b() => print(a);',
        "$one/lib/src/b.dart": 'const String a = "packages/fonts/a.ttf";',
      };
      expect(
        await unused(
          "dependencies:\n  fonts: ^1.0.0\n"
          "  # code-rules: allowed (native libraries only)\n  libs: ^1.0.0\n",
          files,
        ),
        isEmpty,
      );
    });
  });

  group("code that does not resolve", () {
    Matcher unresolved(List<String> places) => throwsA(
      isA<UnresolvedCode>()
          .having((error) => error.places, "places", places)
          .having((error) => "$error", "text", contains("build_runner")),
    );

    test("a part that was not generated stops the check", () async {
      await expectLater(
        findingsIn("part 'code.mapper.dart';\nclass A {}"),
        unresolved(["$one/lib/src/code.dart:2: code.mapper.dart"]),
      );
      await expectLater(
        findingsIn("part 'code.g.dart';\nclass A {}"),
        unresolved(["$one/lib/src/code.dart:2: code.g.dart"]),
      );
    });

    test("so do imports and exports, in code not converted too", () async {
      const files = {
        "$two/lib/a.dart":
            "import 'gone.dart';\nexport 'package:nowhere/a.dart';",
        "lib/b.dart":
            "import 'dart:io' if (dart.library.js_interop) 'gone.dart';",
      };
      await expectLater(
        findingsIn("", files: files),
        unresolved([
          "lib/b.dart:1: gone.dart",
          "$two/lib/a.dart:1: gone.dart",
          "$two/lib/a.dart:2: package:nowhere/a.dart",
        ]),
      );
    });

    test("a package outside the workspace may lack its dependencies", () async {
      const files = {
        "website/pubspec.yaml": "name: website\n",
        "website/lib/a.dart": "import 'package:jaspr/jaspr.dart';",
      };
      expect(await findingsIn("", files: files), isEmpty);
    });
  });

  test("only converted code is judged", () async {
    const files = {"$two/lib/b.dart": "void unused() {}"};
    expect(
      await findingsIn("void f() {}", files: files, converted: {}),
      isEmpty,
    );
    expect(
      await findingsIn("void f() {}", files: files, converted: {two}),
      hasLength(1),
    );
  });
}

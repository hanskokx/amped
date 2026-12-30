// The first resolution reads the whole SDK, which a busy machine can take
// more than the default 30 seconds over.
@Timeout(Duration(minutes: 3))
library;

import "package:flutter_test/flutter_test.dart";

import "code_rules_fixture.dart";

void main() {
  tearDownAll(disposeFixtures);

  group("constant-message", () {
    test("a literal is not found", () async {
      expect(
        await rulesInClass(
          'void a() => Arcane.log("a");\n'
          'void b() => Arcane.log("a " "b", metadata: {"c": "\$this"});',
        ),
        isEmpty,
      );
    });

    test("a const identifier is not found", () async {
      expect(
        await rulesInClass(
          'static const _message = "a";\n'
          "void a() => Arcane.log(_message);\n"
          "void b() => Arcane.log(_Fixture._message);",
        ),
        isEmpty,
      );
    });

    test("an interpolated value is found, on the line of the call", () async {
      final found = await findingsIn(
        "$imports/// A fixture.\nclass _Fixture {\n"
        'void a(int b) => Arcane.log(\n"a \$b",\n);\n}',
      );
      expect(found.single.rule, "constant-message");
      expect(found.single.line, 7);
    });

    test("a variable, a field or a choice of two is found", () async {
      expect(
        await rulesInClass(
          'final _field = "a";\n'
          "void a() => Arcane.log(_field);\n"
          'void b() { final message = "a"; Arcane.log(message); }\n'
          'void c(bool d) => Arcane.log(d ? "a" : "b");',
        ),
        ["constant-message", "constant-message", "constant-message"],
      );
    });

    test("the logger behind Arcane.log is held to it too", () async {
      expect(
        await rulesInClass(
          'void a(int b) => Arcane.logger.log("a \$b");\n'
          'void c() => Arcane.logger.log("a");',
        ),
        ["constant-message"],
      );
    });

    test(
      "passing Arcane.log on is found, naming it in a comment not",
      () async {
        expect(
          await rulesInClass(
            "/// See [Arcane.log].\n"
            "void Function(String) a() => Arcane.log;",
          ),
          ["constant-message"],
        );
      },
    );

    test("debugPrint is found, called, passed on or replaced", () async {
      expect(
        await rulesInClass(
          'void a() => debugPrint("a");\n'
          "Object b() => debugPrint;\n"
          "void c() { debugPrint = (message, {wrapWidth}) {}; }",
        ),
        ["constant-message", "constant-message", "constant-message"],
      );
    });

    test("another method called log is not found", () async {
      expect(
        await rulesInClass(
          "void log(String message) {}\n"
          'void a(int b) => log("a \$b");',
        ),
        isEmpty,
      );
    });
  });

  group("constant-message in the other ways to log", () {
    test("developer.log is held to a constant", () async {
      expect(
        await rulesInClass(
          'void a(int b) => developer.log("a \$b");\n'
          'void c() => developer.log("a", name: "b");',
        ),
        ["constant-message"],
      );
    });

    test("so is the label of debugPrintStack", () async {
      expect(
        await rulesInClass(
          'void a(int b) => debugPrintStack(label: "a \$b");\n'
          'void c() => debugPrintStack(label: "a");\n'
          "void d() => debugPrintStack();",
        ),
        ["constant-message"],
      );
    });
  });

  group("constant-message in a wrapper", () {
    test("a parameter that callers may give anything is found", () async {
      expect(
        await rulesInClass("void _log(String message) => Arcane.log(message);"),
        ["constant-message"],
      );
    });

    test("one marked @mustBeConst is not, and callers are checked", () async {
      expect(
        await rulesInClass(
          "void _log(@mustBeConst String message) => Arcane.log(message);\n"
          'void a() => _log("a");\n'
          'void b(int c) => _log("a \$c");',
        ),
        ["constant-message"],
      );
    });

    test("a named parameter works the same", () async {
      expect(
        await rulesInClass(
          "void _log({@mustBeConst required String message}) =>\n"
          "    Arcane.log(message);\n"
          'void a() => _log(message: "a");\n'
          'void b(int c) => _log(message: "a \$c");',
        ),
        ["constant-message"],
      );
    });

    test("a wrapper may hand its message to another", () async {
      expect(
        await rulesInClass(
          "void _log(@mustBeConst String message) => Arcane.log(message);\n"
          "void _warn(@mustBeConst String message) => _log(message);",
        ),
        isEmpty,
      );
    });

    test("a wrapper passed on is found, as its callers are unknown", () async {
      expect(
        await rulesInClass(
          "void _log(@mustBeConst String message) => Arcane.log(message);\n"
          "Object a() => _log;",
        ),
        ["constant-message"],
      );
    });

    test("a closure is no wrapper, as its callers are unknown", () async {
      expect(
        await rulesInClass(
          "Object a() => (@mustBeConst String message) => Arcane.log(message);",
        ),
        ["constant-message"],
      );
    });

    test("a super parameter that forwards a message is marked too", () async {
      const base =
          "/// A fixture.\nclass _Base {\n"
          "_Base(@mustBeConst String message) { Arcane.log(message); }\n}\n"
          "/// A fixture.\nclass _Fixture extends _Base {\n";
      expect(
        await rulesIn("${base}_Fixture(super.message);\n}"),
        ["constant-message"],
      );
      expect(
        await rulesIn("${base}_Fixture(@mustBeConst super.message);\n}"),
        isEmpty,
      );
    });

    test("a constructor passed on is found, called it is not", () async {
      expect(
        await rulesInClass(
          "_Fixture(@mustBeConst String message) { Arcane.log(message); }\n"
          "_Fixture.named(@mustBeConst String message) {\n"
          "  Arcane.log(message);\n}\n"
          "static Object a() => _Fixture.new;\n"
          "static Object b() => _Fixture.named;\n"
          'static _Fixture d() => _Fixture.named("a");\n'
          'static _Fixture e() => .named("a");',
        ),
        ["constant-message", "constant-message"],
      );
    });

    test("a constant parameter that is no text is no message", () async {
      expect(
        await rulesInClass("Object a(int b) => IconData(b);"),
        isEmpty,
      );
    });
  });

  group("log-in-build", () {
    test("a log in build is found, and in a closure inside it", () async {
      expect(
        await rulesInClass(
          "Widget build(BuildContext context) {\n"
          'Arcane.log("a");\n'
          'return Builder(builder: (_) { Arcane.log("b"); return b; });\n'
          "}\n"
          "Widget get b => const SizedBox();",
        ),
        ["log-in-build", "log-in-build"],
      );
    });

    test("a log in paint is found, of a painter or a render object", () async {
      expect(
        await rulesInClass(
          'void paint(Canvas canvas, Size size) => Arcane.log("a");',
        ),
        ["log-in-build"],
      );
      expect(
        await rulesInClass(
          "void paint(PaintingContext context, Offset offset) =>\n"
          '    Arcane.log("a");',
        ),
        ["log-in-build"],
      );
    });

    test("a log through a wrapper is found", () async {
      expect(
        await rulesInClass(
          "void _log(@mustBeConst String message) => Arcane.log(message);\n"
          'Widget build(BuildContext context) { _log("a"); return b; }\n'
          "Widget get b => const SizedBox();",
        ),
        ["log-in-build"],
      );
    });

    test("a callback given to an `on` argument is not found", () async {
      expect(
        await rulesInClass(
          "Widget build(BuildContext context) => GestureDetector(\n"
          'onTap: () => Arcane.log("a"),\n'
          'onPanEnd: context.mounted ? (_) { Arcane.log("b"); } : null,\n'
          "child: const SizedBox(),\n);",
        ),
        isEmpty,
      );
    });

    test("a builder is, in a callback too, and so is a call for one", () async {
      expect(
        await rulesInClass(
          "VoidCallback _log(@mustBeConst String message) {\n"
          "  Arcane.log(message);\n  return () {};\n}\n"
          "Widget build(BuildContext context) => ListView.builder(\n"
          "itemBuilder: (_, _) {\n"
          '  Arcane.log("a");\n'
          "  return GestureDetector(\n"
          '    onTap: _log("b"),\n'
          "    onLongPress: () => Builder(\n"
          '      builder: (_) { Arcane.log("c"); return const SizedBox(); },\n'
          "    ),\n"
          "  );\n"
          "},\n);",
        ),
        List.filled(3, "log-in-build"),
      );
    });

    test(
      "a log elsewhere, or in a build that is no widget's, is not",
      () async {
        expect(
          await rulesInClass(
            'void initState() => Arcane.log("a");\n'
            'static void build(String environment) => Arcane.log("b");',
          ),
          isEmpty,
        );
      },
    );
  });
}

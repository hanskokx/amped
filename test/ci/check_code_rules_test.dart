// The first resolution reads the whole SDK, which a busy machine can take
// more than the default 30 seconds over.
@Timeout(Duration(minutes: 3))
library;

import "dart:io";

import "package:analyzer/dart/analysis/analysis_context_collection.dart";
import "package:analyzer/dart/analysis/results.dart";
import "package:analyzer/file_system/overlay_file_system.dart";
import "package:analyzer/file_system/physical_file_system.dart";
import "package:flutter_test/flutter_test.dart";

import "../../tool/ci/check_code_rules.dart";

final String _path = "${Directory.current.path}/lib/code_rules_fixture.dart";

final _files = OverlayResourceProvider(PhysicalResourceProvider.INSTANCE);

/// Shared, as reading the SDK and Flutter takes seconds each time.
final AnalysisContextCollection _collection = AnalysisContextCollection(
  includedPaths: [_path],
  resourceProvider: _files,
  // Under `flutter test` the running executable is not in a Dart SDK.
  sdkPath: "${Platform.environment["FLUTTER_ROOT"]}/bin/cache/dart-sdk",
);

int _stamp = 0;

const String _imports =
    'import "package:arcane_framework/arcane_framework.dart";\n'
    'import "package:flutter/foundation.dart";\n'
    'import "package:flutter/widgets.dart";\n';

/// The findings in [content], resolved as a file of the application that does
/// not exist on disk.
Future<List<Finding>> findingsIn(String content) async {
  _files.setOverlay(_path, content: content, modificationStamp: _stamp++);
  final context = _collection.contextFor(_path);
  context.changeFile(_path);
  await context.applyPendingFileChanges();
  final result = await context.currentSession.getResolvedUnit(_path);
  return check("lib/fixture.dart", result as ResolvedUnitResult);
}

/// The rules [body] breaks, in order.
Future<List<String>> rulesIn(String body) async => [
  for (final finding in await findingsIn("$_imports$body")) finding.rule,
];

/// The rules that [members], of a documented private class, break.
Future<List<String>> rulesInClass(String members) =>
    rulesIn("/// A fixture.\nclass _Fixture {\n$members\n}");

/// The rules that [members], of a documented public class, break.
Future<List<String>> rulesInPublicClass(String members) =>
    rulesIn("/// A fixture.\nclass Fixture {\n$members\n}");

void main() {
  tearDownAll(() => _collection.dispose());

  group("file-length", () {
    String lines(int count) => "//\n" * count;

    test("500 lines are not found, with or without a last newline", () async {
      expect(await findingsIn(lines(500)), isEmpty);
      expect(await findingsIn("${lines(499)}//"), isEmpty);
    });

    test("501 lines are found, at the first line too many", () async {
      final found = await findingsIn(lines(501));
      expect(found.single.rule, "file-length");
      expect(found.single.line, 501);
      expect(found.single.path, "lib/fixture.dart");
      expect((await findingsIn("${lines(500)}//")).single.line, 501);
    });

    test("an allowance on the first line lets a data table through", () async {
      const allowance = "// code-rules: allowed (a table of glyphs)\n";
      expect(await findingsIn("$allowance${lines(501)}"), isEmpty);
      expect(
        (await findingsIn("\n$allowance${lines(501)}")).single.rule,
        "file-length",
      );
    });
  });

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
        "$_imports/// A fixture.\nclass _Fixture {\n"
        'void a(int b) => Arcane.log(\n"a \$b",\n);\n}',
      );
      expect(found.single.rule, "constant-message");
      expect(found.single.line, 6);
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

  group("top-level", () {
    test("a variable, constant, function, getter or setter is found", () async {
      expect(
        await rulesIn(
          "var a = 1;\nconst b = 1;\nvoid c() {}\nint get d => 1;\n"
          "set e(int value) {}",
        ),
        List.filled(5, "top-level"),
      );
    });

    test("private ones are found too", () async {
      expect(
        await rulesIn("final _a = 1;\nconst _b = 1;\nvoid _c() {}"),
        List.filled(3, "top-level"),
      );
    });

    test("main, a member and a typedef are not", () async {
      expect(
        await rulesIn(
          "void main() {}\n"
          "/// A fixture.\nclass _A { static const b = 1; static void c() {} }\n"
          "/// A fixture.\nextension _B on int { int get d => 1; }\n"
          "/// A fixture.\ntypedef E = void Function();",
        ),
        isEmpty,
      );
    });
  });

  group("missing-doc", () {
    test("every kind of type is found, private ones too", () async {
      expect(
        await rulesIn(
          "class A {}\nclass _A {}\nmixin B {}\nclass C = A with B;\n"
          "enum _D { d }\nextension E on int {}\nextension on String {}\n"
          "extension type F(int value) {}\ntypedef G = void Function();",
        ),
        List.filled(9, "missing-doc"),
      );
    });

    test("every kind of public member is found", () async {
      expect(
        await rulesInPublicClass(
          "Fixture();\nFixture.named();\nfinal int a = 1;\n"
          "static const b = 1;\nvoid c() {}\nint get d => 1;\n"
          "set e(int value) {}\nint operator +(int other) => 1;",
        ),
        List.filled(8, "missing-doc"),
      );
      expect(
        await rulesIn("/// A fixture.\nenum A { b, c }"),
        List.filled(2, "missing-doc"),
      );
      expect(
        await rulesIn("/// A fixture.\nmixin A { void b() {} }"),
        ["missing-doc"],
      );
      expect(
        await rulesIn("/// A fixture.\nextension A on int { int b() => 1; }"),
        ["missing-doc"],
      );
    });

    test("a field declared by a primary constructor is found", () async {
      expect(
        await rulesIn(
          "/// A fixture.\n"
          "class A(final int b, int c, final int _d, /// Fine.\nvar int e);",
        ),
        ["missing-doc"],
      );
    });

    test("documented ones are not", () async {
      expect(
        await rulesInPublicClass(
          "/// Makes one.\nFixture();\n/// One.\nfinal int a = 1;\n"
          "/// Does it.\n@mustCallSuper\nvoid c() {}",
        ),
        isEmpty,
      );
      expect(
        await rulesIn("/// A fixture.\nenum A {\n/// One.\nb }"),
        isEmpty,
      );
    });

    test("an ordinary or empty comment does not document", () async {
      expect(await rulesIn("// A fixture.\nclass A {}"), ["missing-doc"]);
      expect(await rulesIn("///\nclass A {}"), ["missing-doc"]);
    });

    test("an override inherits, and a setter shares its getter's", () async {
      expect(
        await rulesInPublicClass(
          "@override\nString toString() => '';\n"
          "/// One.\nint get a => 1;\nset a(int value) {}",
        ),
        isEmpty,
      );
    });

    test("a private member, or one of a private type, is not", () async {
      expect(
        await rulesInPublicClass(
          "/// Makes one.\nFixture();\nFixture._();\nfinal int _a = 1;\n"
          "void _b() {}",
        ),
        isEmpty,
      );
      expect(await rulesInClass("_Fixture();\nfinal int a = 1;"), isEmpty);
    });
  });

  group("the allowance comment", () {
    test("with a reason, lets what is below it through", () async {
      expect(
        await rulesInClass(
          "void a(String b) {\n"
          "  // code-rules: allowed (the text is Flutter's)\n"
          "  Arcane.log(b);\n}",
        ),
        isEmpty,
      );
    });

    test("without a reason, does not", () async {
      for (final comment in ["allowed", "allowed ()", "allowed ( )"]) {
        expect(
          await rulesInClass(
            "void a(String b) {\n  // code-rules: $comment\n"
            "  Arcane.log(b);\n}",
          ),
          ["constant-message"],
          reason: comment,
        );
      }
    });

    test("works above a declaration's comment and annotations", () async {
      expect(
        await rulesIn(
          "// code-rules: allowed (the platform calls it)\n"
          "/// Starts.\n@pragma(\n  'vm:entry-point',\n)\nvoid a() {}",
        ),
        isEmpty,
      );
    });

    test("does not reach past the next line of code", () async {
      expect(
        await rulesIn(
          "// code-rules: allowed (a reason)\nvoid a() {}\nvoid b() {}",
        ),
        ["top-level"],
      );
    });
  });

  group("the converted list", () {
    late Directory root;

    setUp(() {
      root = Directory.systemTemp.createTempSync("code_rules");
      for (final path in [
        "lib/src/app/a.dart",
        "packages/core/one/lib/a.dart",
        "packages/core/one/lib/a.mapper.dart",
        "packages/core/one/test/a_test.dart",
        "packages/core/one_more/lib/a.dart",
      ]) {
        File("${root.path}/$path").createSync(recursive: true);
      }
    });

    tearDown(() => root.deleteSync(recursive: true));

    test("a file outside it is not read", () {
      expect(convertedFiles(root, const {}), isEmpty);
      expect(
        convertedFiles(root, const {"packages/core/one"}).keys,
        ["packages/core/one/lib/a.dart"],
      );
    });

    test("an entry may be a folder or a file", () {
      expect(
        convertedFiles(root, const {
          "lib/src/app",
          "packages/core/one_more/lib/a.dart",
        }).keys,
        ["lib/src/app/a.dart", "packages/core/one_more/lib/a.dart"],
      );
    });

    test("an entry that matches no file is stale", () {
      expect(
        staleEntries(
          const ["lib/src/app/a.dart"],
          const {"lib/src/app", "lib/src/gone"},
        ),
        ["lib/src/gone"],
      );
    });
  });

  test("every composition root is a file that is there", () {
    for (final path in compositionRoots) {
      expect(File(path).existsSync(), isTrue, reason: path);
    }
  });
}

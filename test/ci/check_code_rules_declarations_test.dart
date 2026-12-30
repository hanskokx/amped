// The first resolution reads the whole SDK, which a busy machine can take
// more than the default 30 seconds over.
@Timeout(Duration(minutes: 3))
library;

import "package:flutter_test/flutter_test.dart";

import "code_rules_fixture.dart";

void main() {
  tearDownAll(disposeFixtures);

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

    test("what a public class inherits from a private one is", () async {
      const members =
          "_Base();\nint a = 1;\nvoid b() {}\nint _c = 1;\n"
          "static int d = 1;";
      expect(
        await rulesIn(
          "/// A fixture.\nclass _Base {\n$members\n}\n"
          "/// A fixture.\nclass _Middle extends _Base {}\n"
          "/// A fixture.\nclass A extends _Middle {}",
        ),
        ["missing-doc", "missing-doc"],
      );
      expect(
        await rulesIn(
          "/// A fixture.\nmixin _Base { void b() {} }\n"
          "/// A fixture.\nclass A with _Base {}",
        ),
        ["missing-doc"],
      );
      expect(
        await rulesIn(
          "/// A fixture.\nclass _Base {\n$members\n}\n"
          "/// A fixture.\nclass _A extends _Base {}",
        ),
        isEmpty,
      );
    });
  });
}

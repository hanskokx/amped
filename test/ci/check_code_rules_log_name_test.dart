// The first resolution reads the whole SDK, which a busy machine can take
// more than the default 30 seconds over.
@Timeout(Duration(minutes: 3))
library;

import "package:flutter_test/flutter_test.dart";

import "code_rules_fixture.dart";

void main() {
  tearDownAll(disposeFixtures);

  /// The rules broken by building [control], where `f` is a handler, `c` a
  /// widget and `context` a context.
  Future<List<String>> rulesOf(
    String control, {
    String path = "lib/fixture.dart",
  }) => rulesAt(
    "Object? a(VoidCallback f, Widget c, BuildContext context) => $control;",
    path: path,
  );

  const menu =
      "showPlatformMenu<int>(context: context, "
      "position: RelativeRect.fill, items: []";
  const snackBar = 'platformSnackBar("a", actionLabel: "a", onAction: f';
  const radios = "RadioGroup<int>(groupValue: 1, onChanged: (_) {}, child: c";

  group("log-name", () {
    for (final control in [
      "PlatformTextButton(onPressed: f, child: c)",
      "PlatformTextButton(onPressed: f, logName: null, child: c)",
      "PlatformTextButton.icon(onPressed: f, icon: c, label: c)",
      "PlatformCheckbox(value: true, onChanged: (_) {})",
      "PlatformInkWell(onTap: f, child: c)",
      'MenuStripItem(id: "a", label: "a", onSelected: f)',
      "PlatformPopupMenuItem<int>(onTap: f, child: c)",
      "$snackBar)",
      "$menu)",
      "$radios)",
    ]) {
      test("$control is found", () async {
        expect(await rulesOf(control), ["log-name"]);
      });
    }

    for (final control in [
      'PlatformTextButton(onPressed: f, logName: "a.b", child: c)',
      "PlatformTextButton(onPressed: null, child: c)",
      "PlatformInkWell(child: c)",
      'MenuStripItem(id: "a", label: "a")',
      // The menu it is in logs the value.
      "PlatformPopupMenuItem<int>(value: 1, onTap: f, child: c)",
      'platformSnackBar("a")',
      '$snackBar, actionLogName: "a.b")',
      '$menu, logName: "a.b")',
      'Platform$radios, logName: "a.b")',
      // It has no name to give.
      "GestureDetector(onTap: f, child: c)",
    ]) {
      test("$control is not", () async {
        expect(await rulesOf(control), isEmpty);
      });
    }

    test("a tap outside a field is not a use of it", () async {
      expect(await rulesOf("PlatformTextField(onTapOutside: (_) {})"), isEmpty);
      expect(await rulesOf("PlatformTextField(onSubmitted: (_) {})"), [
        "log-name",
      ]);
    });

    test("a widget that takes a name to pass on is held to it", () async {
      const row =
          "/// A row.\nclass _Row {\n"
          "_Row({this.onTap, this.logName});\n"
          "final VoidCallback? onTap;\nfinal String? logName;\n}\n";
      expect(
        await rulesIn(
          "$row/// B.\nclass _B { Object a() => _Row(onTap: () {}); }",
        ),
        ["log-name"],
      );
    });

    group("a name that is not constant", () {
      const button = "PlatformTextButton(onPressed: () {}, child: b, logName:";
      const getter = r"String get logName => 'a.$this';";

      for (final code in [
        "Object a(Widget b, int c) => $button 'a.\$c');",
        "Object a(Widget b, String c) => $button c);",
        "Object a(Widget b, bool c) => $button c ? 'a.b' : 'a.c');",
        "Object a(Widget b) { final logName = 'a.\$b'; return $button logName); }",
        "$getter\nObject a(Widget b) => $button logName);",
      ]) {
        test("is found: $code", () async {
          expect(await rulesAt(code), ["log-name"]);
        });
      }

      test("is found where a helper is given it, however it is", () async {
        expect(
          await rulesAt(
            "Object a(Widget b, String logName) => $button logName);\n"
            "void c(Widget d, int e) => a(d, 'a.\$e');",
          ),
          ["log-name"],
        );
      });

      test("a constant, or a name passed on, is not", () async {
        expect(
          await rulesAt(
            "_Fixture({this.logName});\n"
            "final String? logName;\n"
            "static const _name = 'a.b';\n"
            "Object a(Widget b) => $button _name);\n"
            "Object c(Widget b) => $button logName);\n"
            "Object d(Widget b, _Fixture e) => $button e.logName);\n"
            "Object f(Widget b, {String? logName}) => $button logName);\n"
            "Object g(Widget b) => f(b, logName: 'a.b');",
          ),
          isEmpty,
        );
      });
    });

    test("the package that draws the controls is not", () async {
      expect(
        await rulesOf(
          "RadioGroup<int>(groupValue: 1, onChanged: (_) {},\n"
          "  child: PlatformTextButton(onPressed: f, child: c))",
          path: "packages/core/amped_platform_ui/lib/a.dart",
        ),
        isEmpty,
      );
    });
  });
}

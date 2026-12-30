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

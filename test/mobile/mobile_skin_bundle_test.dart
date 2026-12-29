import "package:amped_skins/amped_skins.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";

import "../skin_bundle_archive.dart";
import "mobile_harness.dart";

void main() {
  testWidgets("adding a skin bundle shows the picker over the page", (
    tester,
  ) async {
    final h = (await tester.runAsync(MobileHarness.start))!;
    addTearDown(() => tester.runAsync(h.stop));
    await tester.pumpWidget(h.app(const Scaffold()));

    Future<void> settle() async {
      for (var i = 0; i < 20; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 10)),
        );
        await tester.pump(const Duration(milliseconds: 50));
      }
    }

    await tester.runAsync(() async {
      await h.shell.restore();
      await h.shell.skins.importArchive(
        skinBundle(["One", "Two"]),
        fileName: "Pack.zip",
      );
    });
    await settle();
    expect(find.byType(SkinBundlePicker), findsOneWidget);
    // A phone's dialog has no title bar, so the picker names itself.
    expect(find.text("Skin pack"), findsOneWidget);
    expect(find.text("Tap a skin to use it."), findsOneWidget);

    // A second bundle fills the picker already up, rather than stacking one.
    await tester.runAsync(
      () => h.shell.skins.importArchive(
        skinBundle(["Three", "Four"]),
        fileName: "Other.zip",
      ),
    );
    await settle();
    expect(find.byType(SkinBundlePicker), findsOneWidget);
    expect(find.text("Three"), findsOneWidget);
  });
}

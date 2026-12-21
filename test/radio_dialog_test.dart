import "package:amped/src/common/amped_dialog.dart";
import "package:amped_l10n/amped_l10n.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";
import "package:window_dock/window_dock.dart";

import "registered_dialogs.dart";
import "shell_harness.dart";

void main() {
  late ShellHarness h;

  setUpAll(enableFlutterWindowing);

  testWidgets("the radio explorer's dialog is titled and shows the explorer", (
    tester,
  ) async {
    h = (await tester.runAsync(ShellHarness.start))!;
    addTearDown(() => tester.runAsync(h.stop));
    final spec = specOf(AmpedDialog.radio);
    expect(spec.size, const Size(760, 560));

    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(body: spec.body(h.shell, AmpedDialog.radio)),
      ),
    );
    await tester.pump();
    expect(find.text("Top stations"), findsOneWidget);
    expect(find.text("Favorites"), findsOneWidget);
  });

  test("Play > Radio Explorer opens its window", () async {
    h = await ShellHarness.start();
    addTearDown(h.stop);
    h.shell.showRadio();
    expect(h.shell.dialogManager.windows, contains(AmpedDialog.radio));
  });
}

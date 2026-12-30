import "package:amped/src/app/dialog_windows.dart";
import "package:amped/src/common/amped_dialog.dart";
import "package:amped_general_preferences/amped_general_preferences.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";
import "package:window_dock/window_dock.dart";

import "shell_fakes.dart";
import "shell_harness.dart";

void main() {
  setUpAll(enableFlutterWindowing);

  testWidgets("the most used pages come first, and the tray is on General", (
    tester,
  ) async {
    final h = (await tester.runAsync(ShellHarness.start))!;
    addTearDown(() => tester.runAsync(h.stop));
    tester.view.physicalSize = const Size(860, 2000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final ids = [
      for (final spec in h.shell.preferencePages.pages) spec.page.name,
    ];
    expect(ids.last, "backup");
    expect(ids.where((id) => id != "opticalDiscs"), [
      "general",
      "mediaLibrary",
      "mediaSources",
      "downloads",
      "audio",
      "skins",
      "skinsInstalled",
      "skinsOnline",
      "visualization",
      "notifications",
      "video",
      "studio",
      "backup",
    ]);

    h.shell.preferences.select(generalPage);
    await tester.pumpWidget(
      localized(
        DialogWindowContent(shell: h.shell, dialog: AmpedDialog.preferences),
      ),
    );
    await tester.pump(const Duration(seconds: 1));
    await tester.scrollUntilVisible(
      find.text("System tray"),
      300,
      scrollable: find
          .ancestor(
            of: find.text("Appearance"),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    expect(find.text("System tray"), findsOneWidget);
    expect(find.text("Do not use system tray"), findsOneWidget);
    await tester.pump(const Duration(seconds: 2));
  });
}

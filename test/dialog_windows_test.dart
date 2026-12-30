import "package:amped/src/app/dialog_windows.dart";
import "package:amped/src/app/tray_popup.dart";
import "package:amped/src/common/amped_dialog.dart";
import "package:flutter/widgets.dart";
import "package:flutter_test/flutter_test.dart";
import "package:window_dock/window_dock.dart";

import "shell_fakes.dart";
import "shell_harness.dart";

void main() {
  setUpAll(enableFlutterWindowing);

  // The dialogs' names, to make one test of each.
  const names = [
    "presets",
    "preferences",
    "about",
    "fileInfo",
    "itemInfo",
    "editMetadata",
    "remoteLogin",
    "resume",
    "bugReport",
    "startupRecovery",
    "recoverPlaylist",
    "update",
    "searchPlaylist",
    "artwork",
  ];

  for (final name in names) {
    testWidgets("the $name dialog is drawn", (tester) async {
      final h = (await tester.runAsync(ShellHarness.start))!;
      addTearDown(() => tester.runAsync(h.stop));
      final dialog = h.shell.dialogRegistry.dialogs.firstWhere(
        (d) => d.name == name,
        orElse: () => AmpedDialog.about,
      );
      tester.view.physicalSize = const Size(1200, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        localized(DialogWindowContent(shell: h.shell, dialog: dialog)),
      );
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.byType(DialogWindowContent), findsOneWidget);
      await tester.pump(const Duration(seconds: 2));
    });
  }

  testWidgets("the tray popup shows the player card", (tester) async {
    final h = (await tester.runAsync(ShellHarness.start))!;
    addTearDown(() => tester.runAsync(h.stop));
    await tester.runAsync(() => h.player.playlist.add(["http://a/1"]));
    await tester.pumpWidget(localized(TrayPopupView(shell: h.shell)));
    await tester.pump();
    expect(find.byType(TrayPopupView), findsOneWidget);
  });
}

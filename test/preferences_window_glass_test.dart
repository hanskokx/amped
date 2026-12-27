import "package:amped/src/app/dialog_windows.dart";
import "package:amped/src/common/amped_dialog.dart";
import "package:amped_platform_ui/amped_platform_ui.dart";
import "package:flutter/foundation.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";
import "package:window_dock/window_dock.dart";

import "shell_fakes.dart";
import "shell_harness.dart";

void main() {
  setUpAll(enableFlutterWindowing);

  testWidgets(
    "Preferences leaves a hole for the window's glass on macOS",
    (
      tester,
    ) async {
      final h = (await tester.runAsync(ShellHarness.start))!;
      addTearDown(() => tester.runAsync(h.stop));
      tester.view.physicalSize = const Size(860, 560);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        localized(
          DialogWindowContent(shell: h.shell, dialog: AmpedDialog.preferences),
        ),
      );
      await tester.pump(const Duration(seconds: 1));

      // The Windows variant runs on whatever hosts the test, whose version
      // names no Windows build: it stands for a Windows without Acrylic.
      final mac = defaultTargetPlatform == TargetPlatform.macOS;
      expect(
        find.byType(PlatformGlassBackdrop),
        mac ? findsOneWidget : findsNothing,
      );
      expect(
        tester
            .widget<PlatformSidebar>(find.byType(PlatformSidebar))
            .windowGlass,
        mac,
      );
      // Nothing under the sidebar paints over the glass.
      expect(
        tester.widget<Scaffold>(find.byType(PlatformScaffold)).backgroundColor,
        mac ? const Color(0x00000000) : null,
      );
      await tester.pump(const Duration(seconds: 2));
    },
    variant: const TargetPlatformVariant({
      TargetPlatform.macOS,
      TargetPlatform.windows,
    }),
  );

  testWidgets(
    "a style without glass paints the see-through window all over",
    (tester) async {
      platformLookOverride.value = PlatformLook.yaru;
      addTearDown(() => platformLookOverride.value = null);
      final h = (await tester.runAsync(ShellHarness.start))!;
      addTearDown(() => tester.runAsync(h.stop));
      tester.view.physicalSize = const Size(860, 560);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        localized(
          DialogWindowContent(shell: h.shell, dialog: AmpedDialog.preferences),
        ),
      );
      await tester.pump(const Duration(seconds: 1));

      expect(find.byType(PlatformGlassBackdrop), findsNothing);
      expect(
        find.ancestor(
          of: find.byType(PlatformSidebar),
          matching: find.byKey(const Key("preferences-background")),
        ),
        findsOneWidget,
      );
      await tester.pump(const Duration(seconds: 2));
    },
    variant: TargetPlatformVariant.only(TargetPlatform.macOS),
  );
}

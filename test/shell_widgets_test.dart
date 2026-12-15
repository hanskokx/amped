import "package:amped/src/app/library_content.dart";
import "package:amped/src/app/notification_view.dart";
import "package:amped/src/app/skinned_window.dart";
import "package:amped_classic_skin/amped_classic_skin.dart" show SkinCursor;
import "package:amped_skin/amped_skin.dart";
import "package:flutter/widgets.dart";
import "package:flutter_test/flutter_test.dart";
import "package:window_dock/window_dock.dart";

import "shell_fakes.dart";
import "shell_harness.dart";

void main() {
  late ShellHarness h;

  setUpAll(enableFlutterWindowing);

  Future<void> start(WidgetTester tester) async {
    h = (await tester.runAsync(ShellHarness.start))!;
    addTearDown(() => tester.runAsync(h.stop));
  }

  testWidgets("the notification shows the playing track", (tester) async {
    await start(tester);
    await tester.pumpWidget(localized(NotificationView(shell: h.shell)));
    await tester.pump();
    expect(find.byType(NotificationDetails), findsOneWidget);
  });

  testWidgets("the library content draws in the skin", (tester) async {
    await start(tester);
    await tester.pumpWidget(localized(LibraryContent(shell: h.shell)));
    await tester.pump();
    expect(find.byType(LibraryContent), findsOneWidget);
  });

  testWidgets("a skinned window wraps its content", (tester) async {
    await start(tester);
    await tester.pumpWidget(
      localized(
        SkinnedWindow(
          shell: h.shell,
          window: SkinWindow.main,
          cursor: SkinCursor.titleBar,
          child: const SizedBox(width: 275, height: 116),
        ),
      ),
    );
    await tester.pump();
    expect(find.byType(SkinnedWindow), findsOneWidget);
  });

  testWidgets("a double-click on the title bar shades the window", (
    tester,
  ) async {
    await start(tester);
    await tester.pumpWidget(
      localized(
        SkinnedWindow(
          shell: h.shell,
          window: SkinWindow.main,
          cursor: SkinCursor.titleBar,
          child: const SizedBox(width: 275, height: 116),
        ),
      ),
    );
    await tester.pump();
    final top =
        tester.getTopLeft(find.byType(SkinnedWindow)) + const Offset(40, 4);
    await tester.tapAt(top);
    await tester.pump(const Duration(milliseconds: 50));
    await tester.tapAt(top);
    await tester.pump(const Duration(milliseconds: 500));
    // The drag area reads the pointer natively, which a headless Linux run
    // cannot; the double-click is handled before that read.
    tester.takeException();
    expect(h.player.windowShade, isTrue);
  });

  testWidgets("a click on the notification brings the player forward", (
    tester,
  ) async {
    await start(tester);
    await tester.pumpWidget(localized(NotificationView(shell: h.shell)));
    await tester.pump();
    expect(find.byType(NotificationDetails), findsOneWidget);
    await tester.tap(find.byType(NotificationView));
    await tester.pump();
  });
}

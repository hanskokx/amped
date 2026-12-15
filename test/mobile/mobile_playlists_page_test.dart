import "package:amped/src/mobile/mobile_playlists_page.dart";
import "package:amped_library/amped_library.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";

import "mobile_harness.dart";

void main() {
  late MobileHarness h;

  Future<void> start(WidgetTester tester) async {
    h = (await tester.runAsync(MobileHarness.start))!;
    addTearDown(() => tester.runAsync(h.stop));
    tester.view.physicalSize = const Size(800, 1600);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
  }

  Future<void> show(WidgetTester tester) async {
    await tester.pumpWidget(h.app(MobilePlaylistsPage(shell: h.shell)));
    await tester.pump(const Duration(milliseconds: 300));
  }

  testWidgets("with none saved, it says so", (tester) async {
    await start(tester);
    await show(tester);
    expect(find.text(h.shell.localizations.mobileNoSavedPlaylists), findsOne);
  });

  testWidgets("a saved playlist loads on a tap and can be deleted", (
    tester,
  ) async {
    await start(tester);
    await tester.runAsync(
      () => h.shell.savedPlaylists.create("Road trip", [
        const SavedPlaylistItem("http://a.example/1"),
        const SavedPlaylistItem("http://a.example/2"),
      ]),
    );
    await show(tester);
    expect(find.text("Road trip"), findsOneWidget);
    await tester.tap(find.text("Road trip"));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 200)),
    );

    await tester.tap(find.byType(PopupMenuButton<void Function()>));
    await tester.pumpAndSettle();
    await tester.tap(find.text(h.shell.localizations.delete));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 200)),
    );
    await tester.pump(const Duration(milliseconds: 300));
    expect(h.shell.savedPlaylists.playlists, isEmpty);
  });
}

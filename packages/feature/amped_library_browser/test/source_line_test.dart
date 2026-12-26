import "package:amped_classic_skin/amped_classic_skin.dart";
import "package:amped_l10n/amped_l10n.dart";
import "package:amped_library/amped_library.dart";
import "package:amped_library_browser/amped_library_browser.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";

void main() {
  /// The phone's library with [count] sources, [below] the top of the screen.
  Future<void> show(
    WidgetTester tester, {
    required int count,
    double above = 0,
  }) async {
    tester.view
      ..physicalSize = const Size(390, 800)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates:
            LibraryBrowserLocalizations.localizationsDelegates,
        home: Padding(
          padding: EdgeInsets.only(top: above),
          child: LibraryView(
            settings: const LibraryViewSettings(),
            touch: true,
            sourcesOnTop: true,
            library: MediaLibrary(),
            sections: [
              LibrarySourceSection(
                id: "device",
                kind: LibrarySourceKind.local,
                sources: [
                  for (var i = 1; i <= count; i++)
                    LibrarySource(
                      id: "s$i",
                      label: "Source $i",
                      library: MediaLibrary(),
                    ),
                ],
              ),
            ],
            colors: const PlEditConfig(),
            localizations: lookupAppLocalizations(const Locale("en")),
            onPlay: (_) {},
            onEnqueue: (_) {},
            onAddMedia: () {},
            onContextMenu: (_) {},
          ),
        ),
      ),
    );
    await tester.pump(const Duration(seconds: 1));
  }

  final picker = find.byKey(const ValueKey("source-picker"));

  testWidgets("one source is named, with nothing to drop down", (tester) async {
    await show(tester, count: 1);

    expect(picker, findsNothing);
    expect(find.text("Source 1"), findsOneWidget);
    expect(find.byIcon(Icons.arrow_drop_down), findsNothing);
  });

  testWidgets("the sources drop down from the one picked", (tester) async {
    await show(tester, count: 3);

    await tester.tap(picker);
    await tester.pumpAndSettle();

    expect(
      tester.getTopLeft(find.byKey(const ValueKey("source:s1"))).dy,
      greaterThanOrEqualTo(tester.getBottomLeft(picker).dy),
    );
  });

  testWidgets("they rise from it where there is no room below", (
    tester,
  ) async {
    await show(tester, count: 8, above: 450);

    await tester.tap(picker);
    await tester.pumpAndSettle();

    expect(
      tester.getBottomLeft(find.byKey(const ValueKey("source:s8"))).dy,
      lessThanOrEqualTo(tester.getTopLeft(picker).dy),
    );
  });
}

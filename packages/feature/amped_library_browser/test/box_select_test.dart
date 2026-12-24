import "package:amped_classic_skin/amped_classic_skin.dart";
import "package:amped_l10n/amped_l10n.dart";
import "package:amped_library/amped_library.dart";
import "package:amped_library_browser/amped_library_browser.dart";
import "package:flutter/gestures.dart";
import "package:flutter/services.dart";
import "package:flutter/widgets.dart";
import "package:flutter_test/flutter_test.dart";

void main() {
  final l = lookupAppLocalizations(const Locale("en"));
  const tracks = [
    TrackTags("/m/1", artist: "Ann", album: "Alpha", title: "One"),
    TrackTags("/m/2", artist: "Ann", album: "Alpha", title: "Two"),
    TrackTags("/m/3", artist: "Bo", album: "Beta", title: "Three"),
    TrackTags("/m/4", artist: "Bo", album: "Gamma", title: "Four"),
  ];
  final enqueued = <List<String>>[];
  final menus = <List<String>>[];

  Future<void> show(WidgetTester tester, MusicLayout layout) async {
    menus.clear();
    enqueued.clear();
    final library = MediaLibrary();
    await library.fill((add, _) async => add(tracks));
    await tester.pumpWidget(
      Localizations(
        locale: const Locale("en"),
        delegates: LibraryBrowserLocalizations.localizationsDelegates,
        child: Directionality(
          textDirection: TextDirection.ltr,
          child: MediaQuery(
            data: const MediaQueryData(size: Size(1000, 600)),
            child: Align(
              alignment: Alignment.topLeft,
              child: SizedBox(
                width: 1000,
                height: 600,
                child: LibraryView(
                  library: library,
                  settings: LibraryViewSettings(musicLayout: layout),
                  colors: const PlEditConfig(),
                  localizations: l,
                  onPlay: (_) {},
                  onEnqueue: enqueued.add,
                  onAddMedia: () {},
                  onContextMenu: menus.add,
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 400));
  }

  Future<void> settle(WidgetTester tester) =>
      tester.pump(const Duration(milliseconds: 400));

  Future<void> drag(WidgetTester tester, Offset from, Offset to) async {
    final mouse = await tester.startGesture(
      from,
      kind: PointerDeviceKind.mouse,
    );
    await mouse.moveTo(Offset.lerp(from, to, 0.5)!);
    await mouse.moveTo(to);
    await mouse.up();
    await settle(tester);
  }

  Finder trackRow(String title) => find.text(title);

  /// The tracks the menu of [title]'s row is for: the selection, when the row
  /// is part of it.
  Future<List<String>> selectionAt(WidgetTester tester, String title) async {
    await tester.tap(trackRow(title).first, buttons: kSecondaryButton);
    await settle(tester);
    return menus.last;
  }

  Offset below(WidgetTester tester) =>
      tester.getCenter(trackRow("Four").first) + const Offset(0, 100);

  testWidgets("a box from empty space selects the tracks it covers", (
    tester,
  ) async {
    await show(tester, MusicLayout.tracks);
    await drag(
      tester,
      below(tester),
      tester.getCenter(trackRow("Three").first),
    );
    expect(await selectionAt(tester, "Four"), ["/m/3", "/m/4"]);
  });

  testWidgets("with Ctrl the box adds to the selection", (tester) async {
    await show(tester, MusicLayout.tracks);
    await tester.tap(trackRow("One").first);
    await settle(tester);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await drag(tester, below(tester), tester.getCenter(trackRow("Four").first));
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    expect(await selectionAt(tester, "Four"), ["/m/1", "/m/4"]);
  });

  testWidgets("a click on empty space clears the tracks selected", (
    tester,
  ) async {
    await show(tester, MusicLayout.tracks);
    await tester.tap(trackRow("One").first);
    await settle(tester);
    await tester.tapAt(below(tester), kind: PointerDeviceKind.mouse);
    await settle(tester);
    expect(await selectionAt(tester, "Two"), ["/m/2"]);
  });

  testWidgets("a click on a panel's empty space picks all again", (
    tester,
  ) async {
    await show(tester, MusicLayout.split);
    await tester.tap(find.text("Ann").first);
    await settle(tester);
    expect(trackRow("Three"), findsNothing);
    final row = tester.getCenter(find.text("Ann").first);
    await tester.tapAt(row + const Offset(0, 100));
    await settle(tester);
    expect(trackRow("Three"), findsWidgets);
  });

  testWidgets("a box over the covers picks them", (tester) async {
    await show(tester, MusicLayout.covers);
    final beta = tester.getRect(
      find.byKey(const ValueKey("album:Bo\u0000Beta")),
    );
    final alpha = tester.getRect(
      find.byKey(const ValueKey("album:Ann\u0000Alpha")),
    );
    await drag(tester, beta.center, alpha.center);
    expect(trackRow("One"), findsWidgets);
    expect(trackRow("Three"), findsWidgets);
    expect(trackRow("Four"), findsNothing);
  });

  for (final layout in [
    MusicLayout.drill,
    MusicLayout.split,
    MusicLayout.covers,
  ]) {
    testWidgets("${layout.name}: an artist with one album keeps its panel", (
      tester,
    ) async {
      await show(tester, layout);
      await tester.tap(find.text("Ann").first);
      await settle(tester);
      expect(find.text("Alpha"), findsWidgets);
    });
  }
}

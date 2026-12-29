import "package:amped_l10n/amped_l10n.dart";
import "package:amped_skins/amped_skins.dart";
import "package:amped_skins/src/api/archive_skin_library.dart";
import "package:amped_skins/src/generated/skins_localizations.dart";
import "package:flutter/services.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";

class _Library extends ArchiveSkinLibrary {
  _Library(this.skins);

  final List<ArchiveSkin> skins;

  /// While set, browsing fails with it.
  Object? failure;
  final List<String> queries = [];
  final List<SkinKind> kinds = [];
  bool online = true;
  Set<SkinKind> down = const {};

  @override
  Future<bool> isOnline() async => online;
  final List<SkinSort> sorts = [];
  final List<String> downloaded = [];
  bool failDownload = false;

  @override
  Future<ArchiveSkinPage> browse({
    String query = "",
    SkinSort sort = SkinSort.popular,
    SkinKind kind = SkinKind.all,
    int offset = 0,
  }) async {
    kinds.add(kind);
    queries.add(query);
    sorts.add(sort);
    final error = failure;
    if (error != null) throw Exception("$error");
    final list = query.isEmpty || query == "none" ? skins : <ArchiveSkin>[];
    final shown = query == "none" ? <ArchiveSkin>[] : list;
    return ArchiveSkinPage(shown, shown.length, down: down);
  }

  @override
  Future<Uint8List> screenshot(ArchiveSkin skin) async =>
      Future.error("no preview");

  @override
  Future<Uint8List> download(ArchiveSkin skin) async {
    downloaded.add(skin.id);
    if (failDownload) throw Exception("offline");
    return Uint8List.fromList([1]);
  }
}

ArchiveSkin _skin(String id, String name) => ArchiveSkin(id: id, name: name);

void main() {
  final l = lookupSkinsLocalizations(const Locale("en"));

  Future<void> pump(
    WidgetTester tester,
    _Library library, {
    bool handheld = false,
    List<String?>? installs,
  }) async {
    tester.view
      ..physicalSize = handheld ? const Size(400, 800) : const Size(1000, 800)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: const [
          ...AppLocalizations.localizationsDelegates,
          SkinsLocalizations.delegate,
        ],
        supportedLocales: SkinsLocalizations.supportedLocales,
        home: Scaffold(
          body: SkinBrowserPage(
            library: library,
            handheld: handheld,
            install: (bytes, {name, fileName, source}) async {
              installs?.add(fileName);
              return throw const FormatException("not a skin");
            },
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  for (final handheld in [false, true]) {
    final where = handheld ? "on a handheld" : "on the desktop";

    testWidgets("$where, a failed load says so and Retry loads again", (
      tester,
    ) async {
      final library = _Library([_skin("a", "Alpha")])
        ..failure = Exception("no network");
      await pump(tester, library, handheld: handheld);

      expect(find.text(l.skinBrowserRetry), findsOneWidget);
      expect(find.text("Alpha"), findsNothing);

      library.failure = null;
      await tester.tap(find.text(l.skinBrowserRetry));
      await tester.pumpAndSettle();
      expect(find.text(l.skinBrowserRetry), findsNothing);
      expect(find.text("Alpha"), findsOneWidget);
    });

    testWidgets("$where, offline and unreachable read differently", (
      tester,
    ) async {
      final library = _Library([_skin("a", "Alpha")])
        ..failure = Exception("no network")
        ..online = false;
      await pump(tester, library, handheld: handheld);
      expect(find.text(l.skinBrowserOffline), findsOneWidget);

      library.online = true;
      await tester.tap(find.text(l.skinBrowserRetry));
      await tester.pumpAndSettle();
      expect(find.text(l.skinBrowserUnreachable), findsOneWidget);
    });

    testWidgets("$where, a search with no matches says so; clearing "
        "it brings the skins back", (tester) async {
      final library = _Library([_skin("a", "Alpha")]);
      await pump(tester, library, handheld: handheld);

      await tester.enterText(find.byType(TextField), "none");
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await tester.pumpAndSettle();
      expect(find.text(l.skinBrowserNoResults), findsOneWidget);
      expect(find.text("Alpha"), findsNothing);

      // Submitting the same text again is not a new search.
      final before = library.queries.length;
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await tester.pumpAndSettle();
      expect(library.queries.length, before);

      if (handheld) {
        await tester.tap(find.byTooltip(l.skinBrowserClear));
      } else {
        await tester.enterText(find.byType(TextField), "");
        await tester.testTextInput.receiveAction(TextInputAction.search);
      }
      await tester.pumpAndSettle();
      expect(find.text("Alpha"), findsOneWidget);
      expect(find.text(l.skinBrowserNoResults), findsNothing);
    });
  }

  testWidgets("a source that is down leaves the filter and the credit", (
    tester,
  ) async {
    final library = _Library([_skin("a", "Alpha")])
      ..down = {SkinKind.audacious};
    await pump(tester, library, handheld: false);

    expect(find.textContaining("gnome-look.org"), findsNothing);
    expect(find.textContaining("archive.org"), findsOneWidget);
    await tester.tap(find.byTooltip(l.skinBrowserFilter));
    await tester.pumpAndSettle();
    expect(find.text(l.skinKindModern), findsOneWidget);
    expect(find.text(l.skinKindAudacious), findsNothing);
  });

  testWidgets("with only gnome-look left, there is nothing to filter", (
    tester,
  ) async {
    final library = _Library([_skin("a", "Alpha")])
      ..down = {SkinKind.classic, SkinKind.modern};
    await pump(tester, library, handheld: false);

    expect(find.byTooltip(l.skinBrowserFilter), findsNothing);
    expect(find.textContaining("gnome-look.org"), findsOneWidget);
    expect(find.textContaining("archive.org"), findsNothing);
  });

  testWidgets("on a handheld, the sort button sorts and the grid refreshes", (
    tester,
  ) async {
    final library = _Library([_skin("a", "Alpha"), _skin("b", "Beta")]);
    await pump(tester, library, handheld: true);

    await tester.tap(find.byTooltip(l.skinBrowserSort));
    await tester.pumpAndSettle();
    await tester.tap(find.text(l.skinSortNewest));
    await tester.pumpAndSettle();
    expect(library.sorts.last, SkinSort.newest);

    // Choosing the order that is on keeps the list as it is.
    await tester.tap(find.byTooltip(l.skinBrowserSort));
    await tester.pumpAndSettle();
    await tester.tap(find.text(l.skinSortNewest).last);
    await tester.pumpAndSettle();
    final loads = library.queries.length;

    // The button closes the menu it opened.
    await tester.tap(find.byTooltip(l.skinBrowserSort));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip(l.skinBrowserSort));
    await tester.pumpAndSettle();
    expect(find.text(l.skinSortRandom), findsNothing);

    await tester.fling(
      find.byType(CustomScrollView),
      const Offset(0, 400),
      1000,
    );
    await tester.pumpAndSettle();
    expect(library.queries.length, greaterThan(loads));
    expect(find.text("Alpha"), findsOneWidget);
  });

  testWidgets("a download that fails shows Retry in the preview", (
    tester,
  ) async {
    final library = _Library([_skin("a", "Alpha"), _skin("b", "Beta")])
      ..failDownload = true;
    final installs = <String?>[];
    await pump(tester, library, installs: installs);

    await tester.tap(find.text("Alpha"));
    await tester.pumpAndSettle();
    expect(find.byType(Dialog), findsOneWidget);
    await tester.tap(find.text(l.skinBrowserUse));
    await tester.pumpAndSettle();
    expect(library.downloaded, ["a"]);
    expect(find.text(l.skinBrowserRetry), findsOneWidget);

    // The arrows bound the preview: no skin before the first.
    final previous = tester.widget<IconButton>(
      find.widgetWithIcon(IconButton, Icons.chevron_left),
    );
    expect(previous.onPressed, isNull);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
    await tester.pumpAndSettle();
    expect(
      find.descendant(of: find.byType(Dialog), matching: find.text("Alpha")),
      findsOneWidget,
    );

    await tester.tap(find.widgetWithIcon(IconButton, Icons.chevron_right));
    await tester.pumpAndSettle();
    final next = tester.widget<IconButton>(
      find.widgetWithIcon(IconButton, Icons.chevron_right),
    );
    expect(next.onPressed, isNull);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pumpAndSettle();
    expect(
      find.descendant(of: find.byType(Dialog), matching: find.text("Beta")),
      findsOneWidget,
    );
  });
}

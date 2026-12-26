import "dart:convert";
import "dart:io";

import "package:amped_l10n/amped_l10n.dart";
import "package:amped_skins/amped_skins.dart";
import "package:amped_skins/src/api/archive_skin_library.dart";
import "package:amped_skins/src/generated/skins_localizations.dart";
import "package:flutter/gestures.dart";
import "package:flutter/services.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";

class _FakeLibrary extends ArchiveSkinLibrary {
  _FakeLibrary(this.pages);

  final Map<String, List<ArchiveSkin>> pages;
  final List<String> queries = [];
  final List<int> offsets = [];
  final List<SkinSort> sorts = [];
  final List<String> downloaded = [];

  @override
  Future<ArchiveSkinPage> browse({
    String query = "",
    SkinSort sort = SkinSort.popular,
    int offset = 0,
  }) async {
    queries.add(query);
    sorts.add(sort);
    offsets.add(offset);
    final list = pages[query] ?? const [];
    final end = (offset + ArchiveSkinLibrary.pageSize).clamp(0, list.length);
    return ArchiveSkinPage(
      list.sublist(offset.clamp(0, end), end),
      list.length,
    );
  }

  @override
  Future<Uint8List> screenshot(ArchiveSkin skin) async =>
      Future.error("no preview");

  @override
  Future<Uint8List> download(ArchiveSkin skin) async {
    downloaded.add(skin.id);
    return Uint8List.fromList([1, 2, 3]);
  }
}

/// A skin named like the file it was uploaded as, `Alpha.wsz`.
ArchiveSkin _skin(String id, String file) =>
    ArchiveSkin(id: id, name: file.replaceFirst(RegExp(r"\.\w+$"), ""));

void main() {
  test("an item's title gives the skin's name, and the install name", () {
    ArchiveSkin of(Object? title, {String? type}) => ArchiveSkin.fromJson({
      "identifier": "id1",
      "title": title,
      "skintype": type,
    });
    expect(of("Winamp Skin: Dark4.wsz").title, "Dark4");
    expect(of("Winamp Skin: Pika_Amp").title, "Pika_Amp");
    expect(
      of("v2 technics white resting by johnnyg0").title,
      "v2 technics white resting by johnnyg0",
    );
    expect(of(null).title, "id1");
    expect(of("Winamp Skin: Dark4.zip").installFileName, "Dark4.wsz");
    expect(
      of("Winamp Skin: Godsend.wal", type: "wal").installFileName,
      "Godsend.wal",
    );
    expect(
      of("x").previewUrl.toString(),
      "https://archive.org/services/img/id1",
    );
  });

  test("the query narrows to skins, and to titles with every word", () {
    expect(
      ArchiveSkinLibrary.queryFor(""),
      "collection:winampskins AND skintype:(wsz OR wal)",
    );
    // Query syntax in what was typed is only text.
    expect(
      ArchiveSkinLibrary.queryFor('dark "amp" OR (x'),
      "collection:winampskins AND skintype:(wsz OR wal) AND "
      "title:(dark AND amp AND OR AND x)",
    );
    expect(
      ArchiveSkinLibrary.queryFor("  !! "),
      ArchiveSkinLibrary.queryFor(""),
    );
  });

  test("browse and download talk to the archive", () async {
    // The test binding stubs HTTP out; this one talks to a local server.
    HttpOverrides.global = null;
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() => server.close(force: true));
    final paths = <Uri>[];
    server.listen((request) async {
      paths.add(request.uri);
      request.response.headers.contentType = ContentType.json;
      switch (request.uri.path) {
        case "/advancedsearch.php":
          request.response.write(
            jsonEncode({
              "response": {
                "numFound": 2,
                "docs": [
                  {"identifier": "a", "title": "Winamp Skin: A.wsz"},
                  {"identifier": "b", "title": "B", "skintype": "wal"},
                ],
              },
            }),
          );
        case "/metadata/a/files":
          request.response.write(
            jsonEncode({
              "result": [
                {"name": "A.png"},
                {"name": "A[1].wsz"},
              ],
            }),
          );
        default:
          request.response.add([7, 8, 9]);
      }
      await request.response.close();
    });
    // A client lasts one request, so each call gets a new one.
    HttpClient client() =>
        HttpClient()
          ..connectionFactory = (uri, proxyHost, proxyPort) =>
              Socket.startConnect(server.address, server.port);
    final library = ArchiveSkinLibrary(clientFactory: client);
    final page = await library.browse(
      query: "dark",
      sort: SkinSort.newest,
      offset: 24,
    );
    expect(page.total, 2);
    expect(page.next, 26);
    expect(page.skins.map((s) => s.id), ["a", "b"]);
    expect(page.skins.map((s) => s.modern), [false, true]);
    final query = paths.single.queryParametersAll;
    expect(query["sort[]"], ["addeddate desc"]);
    expect(query["page"], ["2"]);
    expect(query["fl[]"], contains("skintype"));
    expect(query["q"]!.single, contains("title:(dark)"));

    // The skin file is found in the item's listing, not guessed at.
    expect(await library.download(page.skins.first), [7, 8, 9]);
    expect(paths.last.path, "/download/a/A%5B1%5D.wsz");
  });

  testWidgets("a download that cannot load says so and is not installed", (
    tester,
  ) async {
    var reports = 0;
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: const [
          ...AppLocalizations.localizationsDelegates,
          SkinsLocalizations.delegate,
        ],
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: SkinBrowserPage(
            onReportBug: () => reports++,
            library: _FakeLibrary({
              "": [_skin("a", "Alpha.wsz")],
            }),
            handheld: true,
            install: (bytes, {name, fileName}) async =>
                throw const SkinLoadException("Alpha"),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.download));
    await tester.pumpAndSettle();

    final l = lookupAppLocalizations(const Locale("en"));
    expect(find.text(l.skinLoadFailed("Alpha")), findsOneWidget);
    await tester.tap(find.text(l.aboutReportBug));
    await tester.pumpAndSettle();
    expect(reports, 1);
    expect(find.text(l.skinLoadFailed("Alpha")), findsNothing);
    expect(find.byIcon(Icons.check), findsNothing);
    expect(find.byIcon(Icons.refresh), findsOneWidget);
  });

  testWidgets("on a handheld, modern skins are left out and paging goes on", (
    tester,
  ) async {
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    // A first page of nothing but modern skins, then two classic ones.
    final library = _FakeLibrary({
      "": [
        for (var i = 0; i < ArchiveSkinLibrary.pageSize; i++)
          ArchiveSkin(id: "m$i", name: "Modern $i", modern: true),
        _skin("a", "Alpha.wsz"),
        _skin("b", "Beta.wsz"),
      ],
    });
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: const [
          ...AppLocalizations.localizationsDelegates,
          SkinsLocalizations.delegate,
        ],
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: SkinBrowserPage(
            library: library,
            handheld: true,
            install: (bytes, {name, fileName}) async =>
                throw const FormatException(),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text("Alpha"), findsOneWidget);
    expect(find.textContaining("Modern"), findsNothing);
    expect(library.offsets, [0, ArchiveSkinLibrary.pageSize]);
    // No hover on a touch screen: the buttons are there already.
    expect(find.byIcon(Icons.download), findsNWidgets(2));

    // A swipe in the preview steps to the next skin.
    await tester.tap(find.text("Alpha"));
    await tester.pumpAndSettle();
    final preview = find.byType(Dialog);
    await tester.fling(preview, const Offset(-200, 0), 1000);
    await tester.pumpAndSettle();
    expect(
      find.descendant(of: preview, matching: find.text("Beta")),
      findsOneWidget,
    );

    // Tapping the picture opens it full screen; tapping again goes back.
    await tester.tapAt(tester.getCenter(preview));
    await tester.pumpAndSettle();
    expect(find.byType(InteractiveViewer), findsOneWidget);
    await tester.tap(find.byType(InteractiveViewer));
    await tester.pumpAndSettle();
    expect(find.byType(InteractiveViewer), findsNothing);
    expect(find.byType(Dialog), findsOneWidget);
  });

  Future<_FakeLibrary> pump(
    WidgetTester tester,
    _FakeLibrary library,
    List<String?> installs,
  ) async {
    tester.view.physicalSize = const Size(1000, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: const [
          ...AppLocalizations.localizationsDelegates,
          SkinsLocalizations.delegate,
        ],
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: SkinBrowserPage(
            library: library,
            install: (bytes, {name, fileName}) async {
              installs.add(fileName);
              throw UnimplementedError();
            },
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return library;
  }

  testWidgets("searches, and downloads from the hover button", (tester) async {
    final library = _FakeLibrary({
      "": [_skin("a", "Alpha.wsz")],
      "dark": [_skin("b", "Dark4.zip")],
    });
    final installs = <String?>[];
    await pump(tester, library, installs);
    expect(find.text("Alpha"), findsOneWidget);

    await tester.enterText(find.byType(TextField), "dark");
    // No Enter: the search waits for a pause in typing, then runs once.
    await tester.pump(const Duration(milliseconds: 200));
    expect(library.queries, [""]);
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpAndSettle();
    expect(library.queries, ["", "dark"]);
    expect(find.text("Alpha"), findsNothing);

    // The download button only shows while hovering the tile.
    expect(find.byIcon(Icons.download).hitTestable(), findsNothing);
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: tester.getCenter(find.text("Dark4")));
    await tester.pump();
    await tester.tap(find.byIcon(Icons.download));
    await tester.pumpAndSettle();
    expect(library.downloaded, ["b"]);
    expect(installs, ["Dark4.wsz"]);
  });

  testWidgets("loads more as the grid scrolls near its end", (tester) async {
    final library = _FakeLibrary({
      "": [for (var i = 0; i < 60; i++) _skin("s$i", "Skin$i.wsz")],
    });
    await pump(tester, library, []);
    // The first page is not enough to be done; scrolling brings the rest.
    final grid = find.byType(GridView);
    for (var i = 0; i < 6; i++) {
      await tester.drag(grid, const Offset(0, -2000));
      await tester.pumpAndSettle();
    }
    expect(library.offsets.last, greaterThanOrEqualTo(48));
    expect(find.text("Load more"), findsNothing);
  });

  testWidgets("previews, steps with the arrow keys, and scrolls back", (
    tester,
  ) async {
    final library = _FakeLibrary({
      "": [for (var i = 0; i < 24; i++) _skin("s$i", "Skin$i.wsz")],
    });
    await pump(tester, library, []);
    await tester.tap(find.text("Skin0"));
    await tester.pumpAndSettle();
    expect(find.byType(Dialog), findsOneWidget);

    // On desktop the picture is not tappable for a full-screen view.
    await tester.tapAt(tester.getCenter(find.byType(Dialog)));
    await tester.pumpAndSettle();
    expect(find.byType(InteractiveViewer), findsNothing);

    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pumpAndSettle();
    expect(
      find.descendant(of: find.byType(Dialog), matching: find.text("Skin1")),
      findsOneWidget,
    );
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
    await tester.pumpAndSettle();
    expect(
      find.descendant(of: find.byType(Dialog), matching: find.text("Skin0")),
      findsOneWidget,
    );

    // Step far down, then close: the grid scrolls to that skin.
    for (var i = 0; i < 20; i++) {
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pump();
    }
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.byType(Dialog), findsNothing);
    expect(find.text("Skin20").hitTestable(), findsOneWidget);
  });

  testWidgets("sorts, starting over from the top, and credits the archive", (
    tester,
  ) async {
    final library = _FakeLibrary({
      "": [for (var i = 0; i < 30; i++) _skin("s$i", "Skin$i")],
    });
    await pump(tester, library, []);
    expect(library.sorts.toSet(), {SkinSort.popular});

    await tester.tap(find.byTooltip("Sort"));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.byIcon(Icons.check), findsOneWidget);
    await tester.tap(find.text("Newest"));
    await tester.pumpAndSettle();
    final first = library.sorts.indexOf(SkinSort.newest);
    expect(first, isNonNegative);
    expect(library.offsets[first], 0);
    expect(library.sorts.last, SkinSort.newest);

    // The archive's name is the link.
    final credit = find.byWidgetPredicate(
      (widget) =>
          widget is RichText &&
          widget.text.toPlainText().contains("archive.org"),
    );
    expect(credit, findsOneWidget);
  });
}

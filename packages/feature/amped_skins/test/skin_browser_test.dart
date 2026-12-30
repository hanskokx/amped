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
  final List<SkinKind> kinds = [];
  bool online = true;
  Set<SkinKind> down = const {};

  @override
  Future<bool> isOnline() async => online;
  final List<int> offsets = [];
  final List<SkinSort> sorts = [];
  final List<String> downloaded = [];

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

  test("each kind of skin is asked of its own collection", () {
    expect(
      ArchiveSkinLibrary.queryFor("", SkinKind.classic),
      "collection:winampskins AND skintype:wsz",
    );
    expect(
      ArchiveSkinLibrary.queryFor("dark", SkinKind.modern),
      "collection:winampskinsmodern AND skintype:wal AND title:(dark)",
    );
  });

  test("the query narrows to skins, and to titles with every word", () {
    expect(
      ArchiveSkinLibrary.queryFor(""),
      "collection:winampskins AND skintype:wsz",
    );
    // Query syntax in what was typed is only text.
    expect(
      ArchiveSkinLibrary.queryFor('dark "amp" OR (x'),
      "collection:winampskins AND skintype:wsz AND "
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
      kind: SkinKind.modern,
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
    expect(query["q"]!.single, contains("skintype:wal"));

    // The skin file is found in the item's listing, not guessed at.
    expect(await library.download(page.skins.first), [7, 8, 9]);
    expect(paths.last.path, "/download/a/A%5B1%5D.wsz");
  });

  // A library whose every request goes to a local server.
  Future<ArchiveSkinLibrary> served(
    void Function(HttpRequest request) answer,
  ) async {
    HttpOverrides.global = null;
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() => server.close(force: true));
    server.listen((request) async {
      request.response.headers.contentType = ContentType.json;
      answer(request);
      await request.response.close();
    });
    return ArchiveSkinLibrary(
      clientFactory: () =>
          HttpClient()
            ..connectionFactory = (uri, proxyHost, proxyPort) =>
                Socket.startConnect(server.address, server.port),
    );
  }

  Map<String, Object?> listed(String id, String file) => {
    "id": id,
    "name": "Skin $id",
    "downloadname1": file,
    "downloadlink1": "https://files06.pling.com/$id/$file",
  };

  void archive(HttpRequest request) {
    final modern = request.uri.queryParameters["q"]!.contains("skintype:wal");
    request.response.write(
      jsonEncode({
        "response": {
          "numFound": modern ? 2 : 50000,
          "docs": [
            for (final id in modern ? ["m1", "m2"] : ["c1", "c2", "c3"])
              {"identifier": id, "skintype": modern ? "wal" : "wsz"},
          ],
        },
      }),
    );
  }

  test("all skins take turns between the kinds, each searched alike", () async {
    final requests = <Uri>[];
    final library = await served((request) {
      requests.add(request.uri);
      if (request.uri.path == "/advancedsearch.php") return archive(request);
      request.response.write(
        jsonEncode({
          "status": "ok",
          "totalitems": 9,
          "data": [
            for (var i = 0; i < 9; i++) listed("$i", "a$i.tar.gz"),
          ],
        }),
      );
    });
    final page = await library.browse(query: "dark", offset: 24);

    // Audacious skins are a second page's worth on: only its last is left.
    expect(page.skins.map((s) => s.id), [
      "c1",
      "m1",
      "gnomelook_8",
      "c2",
      "m2",
      "c3",
    ]);
    expect(page.next, 48);
    // As far as the classic share can be paged.
    expect(page.total, 1250 * ArchiveSkinLibrary.pageSize);
    final searches = requests.where((u) => u.path == "/advancedsearch.php");
    expect(
      searches.map((u) => u.queryParameters["q"]),
      unorderedEquals([
        ArchiveSkinLibrary.queryFor("dark", SkinKind.classic),
        ArchiveSkinLibrary.queryFor("dark", SkinKind.modern),
      ]),
    );
    expect(searches.map((u) => u.queryParameters["rows"]), ["8", "8"]);
    final other = requests.singleWhere((u) => u.path != "/advancedsearch.php");
    expect(other.queryParameters["search"], "dark");
  });

  test("a collection that lists nothing is down", () async {
    final library = await served((request) {
      if (request.uri.path != "/advancedsearch.php") {
        request.response.statusCode = HttpStatus.gone;
        return;
      }
      if (!request.uri.queryParameters["q"]!.contains("skintype:wal")) {
        return archive(request);
      }
      request.response.write('{"response":{"numFound":0,"docs":[]}}');
    });
    final page = await library.browse();
    expect(page.down, {SkinKind.modern, SkinKind.audacious});
    expect(page.skins.map((s) => s.id), ["c1", "c2", "c3"]);
    await expectLater(
      library.browse(kind: SkinKind.modern),
      throwsA(isA<ArchiveLibraryException>()),
    );
    // A search that matches nothing says nothing about the collection.
    final none = await library.browse(query: "x", kind: SkinKind.modern);
    expect(none.skins, isEmpty);
  });

  test("every source failing is a failure", () async {
    final library = await served(
      (request) => request.response.statusCode = HttpStatus.badGateway,
    );
    await expectLater(
      library.browse(),
      throwsA(isA<ArchiveLibraryException>()),
    );
  });

  test("all skins still list when gnome-look is down", () async {
    final library = await served((request) {
      if (request.uri.path == "/advancedsearch.php") return archive(request);
      request.response.statusCode = HttpStatus.serviceUnavailable;
    });
    final page = await library.browse();
    expect(page.skins.map((s) => s.id), ["c1", "m1", "c2", "m2", "c3"]);
  });

  test("Audacious skins are listed, searched and downloaded", () async {
    final requests = <Uri>[];
    final library = await served((request) {
      requests.add(request.uri);
      if (request.uri.path.startsWith("/ocs/")) {
        request.response.write(
          jsonEncode({
            "status": "ok",
            "totalitems": 2,
            "data": [
              listed("7", "Blue.tar.bz2"),
              if (!request.uri.path.endsWith("/7")) listed("8", "notes.jpg"),
            ],
          }),
        );
      } else {
        request.response.add([4, 2]);
      }
    });
    final page = await library.browse(
      query: "blue",
      sort: SkinSort.newest,
      kind: SkinKind.audacious,
    );
    // A file Amped cannot open is left out.
    expect(page.skins.map((s) => s.title), ["Skin 7"]);
    expect(page.total, 1);
    expect(page.skins.single.installFileName, "Blue.tar.bz2");
    expect(requests.single.queryParameters["search"], "blue");
    expect(requests.single.queryParameters["sortmode"], "new");

    expect(await library.download(page.skins.single), [4, 2]);
    expect(requests[1].path, "/ocs/v1/content/data/7");
    expect(requests[2].path, "/7/Blue.tar.bz2");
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
            onReportSkin: (name, link) => reports++,
            library: _FakeLibrary({
              "": [_skin("a", "Alpha.wsz")],
            }),
            handheld: true,
            install: (bytes, {name, fileName, source}) async =>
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
            install: (bytes, {name, fileName, source}) async =>
                throw const FormatException(),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text("Alpha"), findsOneWidget);
    expect(find.textContaining("Modern"), findsNothing);
    expect(library.offsets, [0, ArchiveSkinLibrary.pageSize]);
    expect(library.kinds.toSet(), {SkinKind.classic});
    expect(find.byTooltip("Filter"), findsNothing);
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
            install: (bytes, {name, fileName, source}) async {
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

  testWidgets("a skin can be reported broken from its preview", (tester) async {
    tester.view.physicalSize = const Size(1000, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final reports = <(String, String)>[];
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: const [
          ...AppLocalizations.localizationsDelegates,
          SkinsLocalizations.delegate,
        ],
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: SkinBrowserPage(
            library: _FakeLibrary({
              "": [_skin("a", "Alpha.wsz")],
            }),
            onReportSkin: (name, link) => reports.add((name, "$link")),
            install: (bytes, {name, fileName, source}) async =>
                throw UnimplementedError(),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text("Alpha"));
    await tester.pumpAndSettle();
    await tester.tap(find.text("Report broken skin"));
    await tester.pumpAndSettle();
    expect(reports, [("Alpha", "https://archive.org/details/a")]);
    expect(find.byType(Dialog), findsNothing);
  });

  testWidgets("filters by classic or modern skins", (tester) async {
    final library = _FakeLibrary({
      "": [_skin("a", "Alpha.wsz")],
    });
    await pump(tester, library, []);
    expect(library.kinds.toSet(), {SkinKind.all});

    await tester.tap(find.byTooltip("Filter"));
    await tester.pumpAndSettle();
    expect(find.text("All skins"), findsOneWidget);
    expect(find.text("Classic skins"), findsOneWidget);
    expect(find.text("Audacious skins"), findsOneWidget);
    await tester.tap(find.text("Modern skins"));
    await tester.pumpAndSettle();
    expect(library.kinds.last, SkinKind.modern);
    expect(library.offsets.last, 0);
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
    expect(find.textContaining("gnome-look.org"), findsOneWidget);
  });
}

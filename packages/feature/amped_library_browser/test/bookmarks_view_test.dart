import "dart:async";

import "package:amped_classic_skin/amped_classic_skin.dart";
import "package:amped_l10n/amped_l10n.dart";
import "package:amped_library/amped_library.dart";
import "package:amped_library_browser/amped_library_browser.dart";
import "package:amped_library_browser/src/screens/library_view_music_body.dart";
import "package:flutter/gestures.dart";
import "package:flutter/services.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";
import "package:window_dock/window_dock.dart";

void main() {
  final l = lookupAppLocalizations(const Locale("en"));
  final l10n = lookupLibraryBrowserLocalizations(const Locale("en"));
  late Bookmarks bookmarks;
  late List<String> calls;
  LibraryViewSettings? left;
  var choices = <NativeMenuItem>[];

  setUp(() {
    calls = [];
    left = null;
    choices = [];
    LibraryView.sourceRequest.value = null;
  });

  /// Bookmarks that were read, made inside the test: a future from outside a
  /// widget test's own clock never completes in it.
  Future<void> open() async {
    final cache = MemoryTagCache();
    bookmarks = Bookmarks(() => cache);
    addTearDown(bookmarks.dispose);
    await bookmarks.load();
  }

  Bookmark mark(
    String title, {
    BookmarkKind kind = BookmarkKind.music,
    int day = 1,
    String? artist,
    Duration? position,
    String note = "",
    int? folderId,
  }) => Bookmark(
    location: "/m/$title.mp3",
    title: title,
    artist: artist,
    position: position,
    note: note,
    folderId: folderId,
    kind: kind,
    added: DateTime(2026, 3, day, 12),
  );

  int idOf(String title) =>
      bookmarks.all.singleWhere((b) => b.title == title).id;

  final library = MediaLibrary();
  LibrarySourceSection section(String id, LibrarySourceKind kind) =>
      LibrarySourceSection(
        id: id,
        kind: kind,
        sources: [
          LibrarySource(
            id: "$id-source",
            label: "$id source",
            library: library,
          ),
        ],
      );
  final local = librarySections(library);

  LibrarySourceSection server() => LibrarySourceSection(
    id: "remote",
    kind: LibrarySourceKind.remote,
    sources: [
      LibrarySource(
        id: "server",
        label: "Server",
        library: library,
        onOpen: () => calls.add("open server"),
      ),
    ],
  );

  Future<void> pump(
    WidgetTester tester, {
    bool touch = false,
    List<LibrarySourceSection>? sections,
    LibraryViewSettings settings = const LibraryViewSettings(),
    double width = 1100,
  }) async {
    tester.view
      ..physicalSize = touch ? const Size(420, 800) : Size(width, 700)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: const [
          ...AppLocalizations.localizationsDelegates,
          LibraryBrowserLocalizations.delegate,
        ],
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: LibraryView(
            touch: touch,
            sourcesOnTop: touch,
            library: library,
            sections: sections ?? local,
            bookmarks: bookmarks,
            settings: settings,
            onSettingsChanged: (settings) => left = settings,
            colors: const PlEditConfig(),
            localizations: l,
            onPlay: (paths) => calls.add("tracks $paths"),
            onEnqueue: (paths) => calls.add("tracks $paths"),
            onContextMenu: (paths) => calls.add("track menu $paths"),
            onRefresh: (id) async => calls.add("refresh $id"),
            onOpenBookmarks: (ids, {required play}) =>
                calls.add("${play ? "play" : "enqueue"} $ids"),
            onBookmarkMenu: (ids) => calls.add("menu $ids"),
            onBookmarkFolderMenu: (id) => calls.add("folder $id"),
            onSourceMenu: (source) => calls.add("row ${source.bookmarks}"),
            onNewBookmarkFolder: (kind) =>
                unawaited(bookmarks.createFolder(kind, "Mix")),
            onShowChoices: (items) => choices = items,
          ),
        ),
      ),
    );
    await tester.pump();
  }

  Future<void> settle(WidgetTester tester) async {
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump(const Duration(milliseconds: 400));
  }

  /// Where a phone's button names the source picked, opens the list of them.
  Future<void> openSources(WidgetTester tester) async {
    final picker = find.byKey(const ValueKey("source-picker"));
    if (picker.evaluate().isEmpty) return;
    await tester.tap(picker);
    await tester.pump();
    await settle(tester);
  }

  Future<void> openRow(WidgetTester tester, BookmarkKind kind) async {
    LibraryView.sourceRequest.value = "$bookmarkSourcePrefix${kind.name}";
    await settle(tester);
  }

  Future<void> doubleClick(WidgetTester tester, Finder finder) async {
    await tester.tap(finder);
    await tester.pump(const Duration(milliseconds: 60));
    await tester.tap(finder);
    await settle(tester);
  }

  /// Each section's id and those of its sources.
  List<String> listed(
    List<LibrarySourceSection> sections, {
    bool videos = true,
  }) => [
    for (final section in withBookmarkRows(
      sections,
      bookmarks,
      label: "Bookmarks",
      videos: videos,
    ))
      "${section.id}: ${[for (final s in section.sources) s.id].join(", ")}",
  ];

  testWidgets("no row without bookmarks", (tester) async {
    await open();
    await pump(tester);
    expect(find.text("Bookmarks"), findsNothing);
    expect(listed(local), [
      "local: local",
    ]);
    await bookmarks.add([mark("One")]);
    await tester.pump();
    expect(find.text("Bookmarks"), findsOneWidget);
  });

  test("each kind's row is in its section", () async {
    await open();
    await bookmarks.add([
      for (final kind in BookmarkKind.values) mark(kind.name, kind: kind),
    ]);
    final sections = [
      // The phone's own music, which has an id of its own.
      section("device", LibrarySourceKind.local),
      section("videos", LibrarySourceKind.videos),
      section("remote", LibrarySourceKind.remote),
      section("podcasts", LibrarySourceKind.podcasts),
      section("audiobooks", LibrarySourceKind.audiobooks),
      section("radio", LibrarySourceKind.radio),
    ];
    expect(listed(sections), [
      "device: device-source, bookmarks:music",
      "videos: videos-source, bookmarks:video",
      "remote: remote-source",
      "podcasts: podcasts-source, bookmarks:podcast",
      "audiobooks: audiobooks-source, bookmarks:audiobook",
      "radio: radio-source, bookmarks:radio",
    ]);
    // By touch no videos are listed.
    expect(listed(sections, videos: false)[1], "videos: videos-source");
  });

  test("a missing section is created", () async {
    await open();
    await bookmarks.add([
      mark("v", kind: BookmarkKind.video),
      mark("b", kind: BookmarkKind.audiobook),
    ]);
    expect(
      listed([
        ...local,
        section("remote", LibrarySourceKind.remote),
        section("radio", LibrarySourceKind.radio),
      ]),
      [
        "local: local",
        "videos: bookmarks:video",
        "remote: remote-source",
        "audiobooks: bookmarks:audiobook",
        "radio: radio-source",
      ],
    );
    expect(listed(local, videos: false), [
      "local: local",
      "audiobooks: bookmarks:audiobook",
    ]);
  });

  testWidgets("folders alone show no row", (tester) async {
    await open();
    await bookmarks.createFolder(BookmarkKind.music, "Later");
    await pump(tester);
    expect(find.text("Bookmarks"), findsNothing);
  });

  for (final touch in [false, true]) {
    testWidgets(
      "removing the last one hides the row and shows another source "
      "(${touch ? "touch" : "desktop"})",
      (tester) async {
        await open();
        await bookmarks.add([mark("One")]);
        await pump(
          tester,
          touch: touch,
          sections: touch ? [section("device", LibrarySourceKind.local)] : null,
        );
        await openRow(tester, BookmarkKind.music);
        expect(find.text("One"), findsOneWidget);
        if (touch) {
          await tester.tap(find.byKey(const ValueKey("library-select")));
          await settle(tester);
          expect(find.text(l10n.mlTouchDone), findsOneWidget);
        }
        await bookmarks.remove([idOf("One")]);
        await settle(tester);
        expect(tester.takeException(), isNull);
        expect(find.byType(MusicBody), findsOneWidget);
        expect(find.text(l10n.mlTouchDone), findsNothing);
        expect(find.text("Bookmarks"), findsNothing);
        expect(find.text("One"), findsNothing);
        expect(find.text(l10n.mlBookmarkCount(0)), findsNothing);
        // A bookmark made later does not take the view back to the row.
        await bookmarks.add([mark("Two")]);
        await settle(tester);
        await openSources(tester);
        expect(find.text("Bookmarks"), findsOneWidget);
        expect(find.text("Two"), findsNothing);
      },
    );
  }

  for (final touch in [false, true]) {
    testWidgets("a Bookmarks row has a menu (${touch ? "touch" : "desktop"})", (
      tester,
    ) async {
      await open();
      await bookmarks.add([mark("One")]);
      await pump(tester, touch: touch);
      await settle(tester);

      if (touch) {
        await openSources(tester);
        await tester.longPress(find.text("Bookmarks"));
      } else {
        await tester.tap(find.text("Bookmarks"), buttons: kSecondaryButton);
      }
      await settle(tester);

      expect(calls, contains("row ${BookmarkKind.music}"));
    });

    testWidgets(
      "a row that was left open is shown once the bookmarks are read "
      "(${touch ? "touch" : "desktop"})",
      (tester) async {
        await open();
        final cache = MemoryTagCache();
        await cache.addBookmark(mark("One"));
        bookmarks = Bookmarks(() => cache);
        addTearDown(bookmarks.dispose);
        await pump(
          tester,
          touch: touch,
          settings: const LibraryViewSettings(sourceId: "bookmarks:music"),
        );
        expect(find.text("One"), findsNothing);
        await bookmarks.load();
        await settle(tester);
        expect(find.text("One"), findsOneWidget);
      },
    );
  }

  for (final (what, store) in [
    ("nothing is kept", MemoryTagCache.new),
    ("there is no database", () => null),
  ]) {
    for (final touch in [false, true]) {
      testWidgets("a row that was left open is given up when $what "
          "(${touch ? "touch" : "desktop"})", (tester) async {
        final kept = store();
        bookmarks = Bookmarks(() => kept);
        addTearDown(bookmarks.dispose);
        await pump(
          tester,
          touch: touch,
          settings: const LibraryViewSettings(sourceId: "bookmarks:music"),
        );
        await bookmarks.load();
        await settle(tester);
        expect(find.byType(MusicBody), findsOneWidget);
        // One made later does not take the view to the row.
        await bookmarks.add([mark("One")]);
        await settle(tester);
        await openSources(tester);
        expect(find.text("Bookmarks"), findsOneWidget);
        expect(find.text("One"), findsNothing);
      });
    }
  }

  testWidgets("by touch a real source is landed on before a Bookmarks row, "
      "and opened", (tester) async {
    await open();
    await bookmarks.add([mark("One")]);
    await pump(tester, touch: true, sections: [server()]);
    await settle(tester);
    expect(calls, ["open server"]);
    expect(find.text("One"), findsNothing);
  });

  testWidgets("by touch a source that comes later is landed on, unless one "
      "was picked", (tester) async {
    await open();
    await bookmarks.add([mark("One")]);
    final radio = LibrarySourceSection(
      id: "radio",
      kind: LibrarySourceKind.radio,
      sources: [
        LibrarySource(
          id: "radio:browse",
          label: "Browse",
          page: (_) => const Text("The directory"),
        ),
      ],
    );
    await pump(tester, touch: true, sections: [radio]);
    expect(find.text("The directory"), findsOneWidget);
    await pump(tester, touch: true, sections: [server(), radio]);
    await settle(tester);
    expect(calls, ["open server"]);
    expect(find.text("The directory"), findsNothing);

    calls.clear();
    await tester.pumpWidget(const SizedBox());
    await pump(tester, touch: true, sections: [radio]);
    await openRow(tester, BookmarkKind.music);
    await pump(tester, touch: true, sections: [server(), radio]);
    await settle(tester);
    expect(calls, isEmpty);
    expect(find.text("One"), findsOneWidget);
  });

  testWidgets("lists title, artist, position, added and note, newest last", (
    tester,
  ) async {
    await open();
    await bookmarks.add([
      mark("New", day: 9),
      mark(
        "Old",
        day: 2,
        artist: "Ann",
        position: const Duration(hours: 1, minutes: 2, seconds: 3),
        note: "The good\npart",
      ),
    ]);
    await pump(tester);
    await openRow(tester, BookmarkKind.music);
    for (final heading in [
      l10n.mlColumnTitle,
      l10n.mlColumnArtist,
      l10n.mlColumnPosition,
      l10n.mlColumnAdded,
      l10n.mlColumnNote,
      "Ann",
      "1:02:03",
      "The good part",
      l10n.mlBookmarkCount(2),
    ]) {
      expect(find.text(heading), findsOneWidget, reason: heading);
    }
    expect(find.textContaining("Mar 2"), findsOneWidget);
    expect(
      tester.getTopLeft(find.text("Old")).dy,
      lessThan(tester.getTopLeft(find.text("New")).dy),
    );
  });

  testWidgets("a narrow list keeps the title and position", (tester) async {
    await open();
    await bookmarks.add([
      mark("One", artist: "Ann", position: const Duration(seconds: 65)),
    ]);
    await pump(tester, width: 480);
    await openRow(tester, BookmarkKind.music);
    expect(tester.takeException(), isNull);
    expect(find.text("One"), findsOneWidget);
    expect(find.text("1:05"), findsOneWidget);
    expect(find.text("Ann"), findsNothing);
  });

  testWidgets("bookmarks in a folder are listed under its name", (
    tester,
  ) async {
    await open();
    await bookmarks.createFolder(BookmarkKind.music, "Later");
    final folder = bookmarks.foldersOf(BookmarkKind.music).single;
    await bookmarks.add([
      mark("Inside", folderId: folder.id),
      mark("Loose", day: 5),
    ]);
    await pump(tester);
    await openRow(tester, BookmarkKind.music);
    final tops = [
      for (final text in ["Loose", "Later", "Inside"])
        tester.getTopLeft(find.text(text)).dy,
    ];
    expect(tops, [...tops]..sort());
    expect(tops.toSet(), hasLength(3));
    await tester.tap(find.text("Later"), buttons: kSecondaryButton);
    await tester.pump();
    expect(calls, ["folder ${folder.id}"]);
  });

  testWidgets("double click plays", (tester) async {
    await open();
    await bookmarks.add([mark("One"), mark("Two", day: 2)]);
    await pump(tester);
    await openRow(tester, BookmarkKind.music);
    await doubleClick(tester, find.text("Two"));
    expect(calls, ["play [${idOf("Two")}]"]);
  });

  testWidgets("the buttons and Enter open what is selected, else all", (
    tester,
  ) async {
    await open();
    await bookmarks.add([mark("One"), mark("Two", day: 2)]);
    final (one, two) = (idOf("One"), idOf("Two"));
    await pump(tester);
    await openRow(tester, BookmarkKind.music);
    await tester.tap(find.text(l10n.mlPlayAll));
    await tester.tap(find.text(l10n.mlEnqueueAll));
    expect(calls, ["play [$one, $two]", "enqueue [$one, $two]"]);
    calls.clear();
    await tester.tap(find.text("One"));
    await settle(tester);
    expect(find.text(l10n.mlBookmarkCount(1)), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
    expect(calls, ["play [$two]", "enqueue [$two]"]);
  });

  testWidgets("End shows the last bookmark, under its folder", (tester) async {
    await open();
    for (var i = 0; i < 5; i++) {
      await bookmarks.createFolder(BookmarkKind.music, "Folder $i");
    }
    final last = bookmarks.foldersOf(BookmarkKind.music).last;
    await bookmarks.add([
      for (var i = 0; i < 50; i++) mark("Song $i", day: 1 + i % 20),
      mark("Last", day: 25, folderId: last.id),
    ]);
    await pump(tester);
    await openRow(tester, BookmarkKind.music);
    expect(find.text("Last"), findsNothing);
    await tester.sendKeyEvent(LogicalKeyboardKey.end);
    await tester.pump();
    expect(find.text("Last"), findsOneWidget);
  });

  testWidgets("a right click opens the menu of the selection", (tester) async {
    await open();
    await bookmarks.add([mark("One"), mark("Two", day: 2)]);
    await pump(tester);
    await openRow(tester, BookmarkKind.music);
    await tester.tap(find.text("Two"), buttons: kSecondaryButton);
    await tester.pump();
    expect(calls, ["menu [${idOf("Two")}]"]);
  });

  testWidgets("a long press opens the menu by touch", (tester) async {
    await open();
    await bookmarks.add([
      mark("One", artist: "Ann", note: "Mine"),
    ]);
    await pump(tester, touch: true);
    await openRow(tester, BookmarkKind.music);
    expect(find.text("Ann · Mine"), findsOneWidget);
    await tester.longPress(find.text("One"));
    await tester.pump();
    expect(calls, ["menu [${idOf("One")}]"]);
  });

  testWidgets("by touch several are selected, and nothing is refreshed", (
    tester,
  ) async {
    await open();
    await bookmarks.add([mark("One"), mark("Two", day: 2)]);
    await pump(tester, touch: true);
    await openRow(tester, BookmarkKind.music);
    await tester.tap(find.byKey(const ValueKey("library-select")));
    await settle(tester);
    await tester.tap(find.byKey(const ValueKey("library-select-all")));
    await settle(tester);
    expect(find.byIcon(Icons.check_box), findsNWidgets(2));
    await tester.fling(find.text("One"), const Offset(0, 400), 1500);
    await settle(tester);
    expect(calls, isEmpty);
  });

  testWidgets("sourceRequest picks the row", (tester) async {
    await open();
    await bookmarks.add([
      mark("Song"),
      mark("Station", kind: BookmarkKind.radio),
    ]);
    final sections = [...local, section("radio", LibrarySourceKind.radio)];
    // Asked for before the view is there.
    LibraryView.sourceRequest.value = "bookmarks:radio";
    await pump(
      tester,
      sections: sections,
      settings: const LibraryViewSettings(collapsed: {"radio"}),
    );
    expect(find.text("Station"), findsOneWidget);
    expect(left?.sourceId, "bookmarks:radio");
    // Its section is unfolded.
    expect(find.text("radio source"), findsOneWidget);
    expect(LibraryView.sourceRequest.value, isNull);
    // And while it is.
    LibraryView.sourceRequest.value = "bookmarks:music";
    await settle(tester);
    expect(find.text("Song"), findsOneWidget);
    expect(left?.sourceId, "bookmarks:music");
    // One that isn't there changes nothing.
    LibraryView.sourceRequest.value = "bookmarks:podcast";
    await settle(tester);
    expect(find.text("Song"), findsOneWidget);
  });

  testWidgets("sourceRequest for no row in particular picks that of the "
      "section on show, else the first", (tester) async {
    await open();
    await bookmarks.add([
      mark("Song"),
      mark("Station", kind: BookmarkKind.radio),
    ]);
    await pump(
      tester,
      sections: [
        ...local,
        section("remote", LibrarySourceKind.remote),
        section("radio", LibrarySourceKind.radio),
      ],
    );
    await tester.tap(find.text("radio source"));
    await settle(tester);
    LibraryView.sourceRequest.value = bookmarkSourcePrefix;
    await settle(tester);
    expect(find.text("Station"), findsOneWidget);
    await tester.tap(find.text("remote source"));
    await settle(tester);
    LibraryView.sourceRequest.value = bookmarkSourcePrefix;
    await settle(tester);
    expect(find.text("Song"), findsOneWidget);
  });

  for (final touch in [false, true]) {
    testWidgets("New folder from the empty space adds one of the row's kind, "
        "listed even while empty${touch ? ", by touch" : ""}", (tester) async {
      await open();
      await bookmarks.add([mark("Station", kind: BookmarkKind.radio)]);
      await pump(
        tester,
        touch: touch,
        sections: [...local, section("radio", LibrarySourceKind.radio)],
      );
      await openRow(tester, BookmarkKind.radio);

      final space =
          tester.getCenter(find.text("Station")) + const Offset(0, 200);
      if (touch) {
        await tester.longPressAt(space);
      } else {
        await tester.tapAt(space, buttons: kSecondaryButton);
      }
      await tester.pump();
      expect(choices.map((i) => i.label), ["New folder..."]);
      choices.single.onSelected!();
      await settle(tester);

      expect(bookmarks.foldersOf(BookmarkKind.radio).single.name, "Mix");
      expect(find.text("Mix"), findsOneWidget);
      // A row's own menu takes its press.
      choices = [];
      await tester.tap(find.text("Station"), buttons: kSecondaryButton);
      await tester.pump();
      expect(choices, isEmpty);
    });
  }
}

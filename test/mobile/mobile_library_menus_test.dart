import "dart:async";

import "package:amped/src/mobile/mobile_library_menus.dart";
import "package:amped_library/amped_library.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";
import "package:window_dock/window_dock.dart" show NativeMenuItem;

import "mobile_harness.dart";

void main() {
  late MobileHarness h;
  late MobileLibraryActions actions;

  const tags = {
    "/m/a.mp3": TrackTags(
      "/m/a.mp3",
      artist: "Band",
      album: "Record",
      title: "Anthem",
    ),
    "/m/b.mp3": TrackTags(
      "/m/b.mp3",
      artist: "Band",
      album: "Record",
      title: "Ballad",
    ),
    "/m/c.mp3": TrackTags("/m/c.mp3", title: "Untitled"),
  };

  Future<void> start(WidgetTester tester) async {
    h = (await tester.runAsync(MobileHarness.start))!;
    addTearDown(() => tester.runAsync(h.stop));
    actions = MobileLibraryActions(
      h.shell,
      tagsOf: (path) => tags[path],
      tracksNear: (_) => tags.values,
      unsubscribe: (subscription) => h.shell.sources.remove(subscription.id),
      unsubscribeServer: (podcast) async {},
    );
  }

  NativeMenuItem item(List<NativeMenuItem> items, String label) =>
      items.firstWhere((i) => i.label == label);

  /// Waits, in real time, until [done] holds (the saved playlists and the
  /// tag cache are written off the test's clock).
  Future<void> until(WidgetTester tester, bool Function() done) async {
    for (var i = 0; i < 100 && !done(); i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 30)),
      );
      await tester.pump(const Duration(milliseconds: 30));
    }
  }

  Future<void> settle(WidgetTester tester) => tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 150)),
  );

  testWidgets("the icons are named for the one-track and many-track labels", (
    tester,
  ) async {
    await start(tester);
    final icons = actions.menuIcons;
    final text = h.shell.localizations;
    expect(icons[text.mlMenuPlay(1)], Icons.play_arrow);
    expect(icons[text.mlMenuPlay(2)], Icons.play_arrow);
    expect(icons[text.mlMenuDeletePlaylist], Icons.delete_outline);
    expect(icons[text.mlMenuUnsubscribe], Icons.remove_circle_outline);
    expect(icons[text.mlMenuRefreshPodcast], Icons.refresh);
  });

  testWidgets("saved playlist items carry the artist and title", (
    tester,
  ) async {
    await start(tester);
    final items = actions.itemsOf(["/m/a.mp3", "/m/c.mp3", "/elsewhere.mp3"]);
    expect(items.map((i) => i.title), ["Band - Anthem", "Untitled", null]);
  });

  testWidgets("a track's menu plays, enqueues and adds to a playlist", (
    tester,
  ) async {
    await start(tester);
    await tester.runAsync(
      () => h.shell.savedPlaylists.create("Mix", const []),
    );
    final text = h.shell.localizations;
    final menu = actions.trackMenu(["/m/a.mp3", "/m/b.mp3"]);
    item(menu, text.mlMenuEnqueue(2)).onSelected!();
    await until(tester, () => h.player.playlist.length == 2);
    expect(h.player.playlist.length, 2);

    final add = item(menu, text.mlMenuAddToPlaylist);
    final mix = add.children.firstWhere((i) => i.label == "Mix");
    mix.onSelected!();
    await until(
      tester,
      () => h.shell.savedPlaylists.playlists.single.items.length == 2,
    );
    final saved = h.shell.savedPlaylists.playlists.single;
    expect(saved.items, hasLength(2));

    item(menu, text.mlMenuPlay(2)).onSelected!();
    await settle(tester);
    expect(item(menu, text.mlMenuRate(2)).children, isNotEmpty);
    expect(item(menu, text.viewItemInfo(2)).onSelected, isNotNull);
  });

  testWidgets("a menu of nothing offers no generated playlist", (
    tester,
  ) async {
    await start(tester);
    final labels = actions.trackMenu(const []).map((i) => i.label);
    expect(labels, isNot(contains(h.shell.localizations.mlMenuGenerate)));
  });

  testWidgets("the generated playlists are made from the library", (
    tester,
  ) async {
    await start(tester);
    final text = h.shell.localizations;
    final menu = actions.trackMenu(["/m/a.mp3"]);
    final generate = item(menu, text.mlMenuGenerate);
    expect(generate.children, isNotEmpty);
    final sameArtist = generate.children.firstWhere(
      (i) => i.label == text.mlGenerateSameArtist,
    );
    expect(sameArtist.children, isNotEmpty);
  });

  testWidgets("a saved playlist's tracks move and are removed", (
    tester,
  ) async {
    await start(tester);
    final text = h.shell.localizations;
    await tester.runAsync(
      () => h.shell.savedPlaylists.create("Mix", [
        const SavedPlaylistItem("/m/a.mp3"),
        const SavedPlaylistItem("/m/b.mp3"),
        const SavedPlaylistItem("/m/c.mp3"),
      ]),
    );
    final id = h.shell.savedPlaylists.playlists.single.id;
    List<String?> locations() => [
      for (final i in h.shell.savedPlaylists.byId(id)!.items) i.location,
    ];

    var menu = actions.playlistTrackMenu(id, [1], ["/m/b.mp3"]);
    expect(item(menu, text.mobileMoveUp).enabled, isTrue);
    item(menu, text.mobileMoveUp).onSelected!();
    await settle(tester);
    expect(locations().first, "/m/b.mp3");

    menu = actions.playlistTrackMenu(id, [2], ["/m/c.mp3"]);
    expect(item(menu, text.mobileMoveDown).enabled, isFalse);
    menu = actions.playlistTrackMenu(id, [0], ["/m/b.mp3"]);
    expect(item(menu, text.mobileMoveUp).enabled, isFalse);
    item(menu, text.mobileMoveDown).onSelected!();
    await settle(tester);
    expect(locations()[1], "/m/b.mp3");

    item(menu, text.mobileRemoveFromPlaylist).onSelected!();
    await settle(tester);
    expect(locations(), hasLength(2));
  });

  testWidgets("a saved playlist's own menu", (tester) async {
    await start(tester);
    final text = h.shell.localizations;
    expect(actions.playlistMenu(999), isEmpty);
    await tester.runAsync(() async {
      await h.shell.savedPlaylists.create("Empty", const []);
      await h.shell.savedPlaylists.create("Mix", [
        const SavedPlaylistItem("/m/a.mp3"),
      ]);
    });
    final empty = h.shell.savedPlaylists.playlists.firstWhere(
      (p) => p.name == "Empty",
    );
    final mix = h.shell.savedPlaylists.playlists.firstWhere(
      (p) => p.name == "Mix",
    );
    expect(
      item(actions.playlistMenu(empty.id), text.mlMenuPlay(2)).enabled,
      isFalse,
    );

    var renamed = -1;
    var menu = actions.playlistMenu(mix.id, rename: (id) => renamed = id);
    item(menu, text.mlMenuRenamePlaylist).onSelected!();
    expect(renamed, mix.id);
    expect(item(menu, text.mlMenuRatePlaylist).children, isNotEmpty);

    item(menu, text.mlMenuEnqueue(2)).onSelected!();
    item(menu, text.mlMenuPlay(2)).onSelected!();
    item(menu, text.mlMenuDuplicatePlaylist).onSelected!();
    await until(tester, () => h.shell.savedPlaylists.playlists.length == 3);
    expect(h.shell.savedPlaylists.playlists, hasLength(3));

    menu = actions.playlistMenu(mix.id);
    item(menu, text.mlMenuDeletePlaylist).onSelected!();
    await settle(tester);
    expect(h.shell.savedPlaylists.byId(mix.id), isNull);
  });

  testWidgets("a new playlist is named in a dialog, or not made", (
    tester,
  ) async {
    await start(tester);
    await tester.pumpWidget(h.app(const SizedBox()));
    final text = h.shell.localizations;
    unawaited(actions.newPlaylist(["/m/a.mp3"]));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), "Fresh");
    await tester.tap(find.text(text.ok));
    await tester.pumpAndSettle();
    await until(tester, () => h.shell.savedPlaylists.playlists.isNotEmpty);
    expect(h.shell.savedPlaylists.playlists.single.name, "Fresh");
    expect(h.shell.savedPlaylists.playlists.single.items, hasLength(1));

    unawaited(actions.newPlaylist());
    await tester.pumpAndSettle();
    await tester.tap(find.text(text.cancel));
    await tester.pumpAndSettle();
    expect(h.shell.savedPlaylists.playlists, hasLength(1));
  });

  testWidgets("an import that fails says so", (tester) async {
    await start(tester);
    await tester.pumpWidget(h.app(const Scaffold(body: SizedBox())));
    await tester.runAsync(actions.importPlaylist);
    await tester.pump();
    expect(find.text(h.shell.localizations.mobileImportFailed), findsOne);
  });

  testWidgets("a track's menu bookmarks it and lists its bookmarks", (
    tester,
  ) async {
    await start(tester);
    final menu = actions.trackMenu(["/m/a.mp3"]);
    expect(menu.map((i) => i.label), isNot(contains("Bookmarks")));
    item(menu, "Bookmark item").onSelected!();
    await until(tester, () => h.shell.bookmarks.all.isNotEmpty);

    expect(h.shell.bookmarks.all.single.location, "/m/a.mp3");
    final kept = item(actions.trackMenu(["/m/a.mp3"]), "Bookmarks");
    expect(kept.children, hasLength(1));
    final several = actions.trackMenu(["/m/a.mp3", "/m/b.mp3"]);
    expect(several.map((i) => i.label), isNot(contains("Bookmarks")));
    expect(several.map((i) => i.label), contains("Bookmark items"));
    expect(actions.menuIcons["Bookmark item"], isNotNull);
    expect(actions.menuIcons["Bookmark items"], isNotNull);
    expect(actions.menuIcons["Bookmarks"], isNotNull);
  });
}

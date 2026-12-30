import "dart:ui" show Locale;

import "package:amped/src/app/bookmark_actions.dart";
import "package:amped/src/mobile/mobile_file_picker.dart";
import "package:amped/src/mobile/mobile_menus.dart";
import "package:amped/src/mobile/mobile_saved_playlists.dart";
import "package:amped/src/mobile/mobile_window_state.dart";
import "package:amped/src/player/audio_engine.dart";
import "package:amped/src/player/player_assembly.dart";
import "package:amped/src/player/player_state.dart";
import "package:amped_classic_skin/amped_classic_skin.dart" show ClassicMenu;
import "package:amped_l10n/amped_l10n.dart";
import "package:amped_library/amped_library.dart";
import "package:amped_skin/amped_skin.dart";
import "package:amped_skins/amped_skins.dart";
import "package:amped_storage/amped_storage.dart";
import "package:flutter_test/flutter_test.dart";
import "package:window_dock/window_dock.dart" show NativeMenuItem;

class _Skins implements SkinManager {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Picking implements MobileFilePicker {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Sources extends Fake implements LibrarySourceManager {
  @override
  bool isBook(String location) => false;
  @override
  bool isPodcast(String location) => false;
  @override
  bool isVideo(String location) => false;
}

class _Saving implements MobileSavedPlaylists {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final text = lookupAppLocalizations(const Locale("en"));
  late PlayerState player;
  late MobileWindowState windows;
  late List<String> messages;
  late List<String> shown;
  late List<String> kept;
  late MobileMenus menus;
  late BookmarkActions bookmarking;
  late int edits;

  NativeMenuItem item(List<NativeMenuItem> items, String label) =>
      items.singleWhere((item) => item.label == label);

  var offersCoffee = false;
  var offersCast = false;
  late MobileMenus Function({bool airPlay}) build;

  setUp(() {
    offersCoffee = false;
    offersCast = false;
    player = PlayerAssembly.create(
      store: MemoryKeyValueStore(),
      engine: AudioEngine(),
    );
    windows = MobileWindowState(
      player: player,
      skins: _Skins(),
      store: MemoryKeyValueStore(),
      changed: () {},
    );
    messages = [];
    shown = [];
    kept = [];
    edits = 0;
    bookmarking = BookmarkActions(
      bookmarks: Bookmarks(() => null),
      sources: _Sources(),
      player: player,
      tagsOf: (_) => null,
      openPaths: (paths, {required play}) async {},
      localizations: () => lookupAppLocalizations(const Locale("en")),
      ask: ({
        required title,
        required message,
        required value,
        allowEmpty = false,
      }) async => null,
      pickFile: () async => null,
      saveFile: (_, _) async {},
      showMessage: (_) {},
    );
    build = ({bool airPlay = false}) => MobileMenus(
      airPlay: airPlay,
      offersCast: () => offersCast,
      showCast: () => shown.add("cast"),
      showAirPlay: () => shown.add("airplay"),
      bookmarkActions: bookmarking,
      editBookmarks: () => edits++,
      player: player,
      localizations: text,
      windowState: windows,
      picking: _Picking(),
      saving: _Saving(),
      ratingItems: (_) => const [],
      radioItems: (entries) => [
        for (final entry in entries)
          if (entry.location.startsWith("http"))
            NativeMenuItem(
              label: "Keep as a favorite",
              onSelected: () => kept.add(entry.location),
            ),
      ],
      generateItems: (entries) => [
        NativeMenuItem(label: "Generate from ${entries.length}"),
      ],
      showMessage: messages.add,
      showSkins: () => shown.add("skins"),
      showPreferences: () => shown.add("preferences"),
      showAbout: () => shown.add("about"),
      showFileInfo: () async => shown.add("file info"),
      showItemInfo: (locations) async => shown.add("item info $locations"),
      replayGuide: () => shown.add("guide"),
      offersCoffee: () => offersCoffee,
      showCoffee: () => shown.add("coffee"),
    );
    menus = build();
  });

  List<String> labels(MobileMenus menus) => [
    for (final entry in menus.mainMenu()) entry.label,
  ];

  test("an iPhone's main menu offers AirPlay beside Cast", () {
    offersCast = true;
    final apple = build(airPlay: true);

    expect(labels(apple), contains("AirPlay"));
    expect(labels(apple), contains("Cast"));
    item(apple.mainMenu(), "AirPlay").onSelected!();
    expect(shown, ["airplay"]);
    expect(apple.mainIcons, contains("AirPlay"));
  });

  test("Android offers Cast only while there is something to cast", () {
    expect(labels(menus), isNot(contains("Cast")));
    expect(labels(menus), isNot(contains("AirPlay")));

    offersCast = true;

    item(menus.mainMenu(), "Cast").onSelected!();
    expect(shown, ["cast"]);
    expect(menus.mainIcons, contains("Cast"));
  });

  test("the main menu has the Bookmarks submenu", () async {
    await player.playlist.add(["/a.mp3"]);
    player.playlist.setCurrent(0);

    final submenu = item(menus.mainMenu(), "Bookmarks");
    item(submenu.children, "Add current as bookmark").onSelected!();
    await pumpEventQueue();
    item(
      item(menus.mainMenu(), "Bookmarks").children,
      "Edit bookmarks",
    ).onSelected!();

    expect(bookmarking.bookmarks.all.single.location, "/a.mp3");
    expect(edits, 1);
    expect(submenu.children.map((i) => i.label), [
      "Add current as bookmark",
      "Bookmark this position",
      "Edit bookmarks",
      "Import bookmarks...",
      "Export bookmarks...",
    ]);
  });

  test("the track menu bookmarks the picked tracks", () async {
    await player.playlist.add(["/a.mp3", "/b.mp3"]);
    expect(item(menus.trackMenu(), "Bookmark item(s)").onSelected, isNull);

    player.playlist.select({1});
    item(menus.trackMenu(), "Bookmark item(s)").onSelected!();
    await pumpEventQueue();

    expect(bookmarking.bookmarks.all.single.location, "/b.mp3");
    expect(item(menus.trackMenu(), "Bookmarks").children, hasLength(1));
  });

  test("the playlist's menu generates from the selection", () async {
    await player.playlist.add(["/a.mp3", "/b.mp3"]);
    player.playlist.select({0, 1});

    expect(menus.trackMenu().map((i) => i.label), contains("Generate from 2"));
  });

  test("the main menu ticks the windows that are open and toggles them", () {
    windows.setOpen(SkinWindow.pl, true);

    final main = menus.items(ClassicMenu.main);

    expect(item(main, text.playlistEditor).checked, isTrue);
    expect(item(main, text.equalizer).checked, isFalse);
    item(main, text.equalizer).onSelected!();
    expect(windows.isWindowVisible(SkinWindow.eq), isTrue);
  });

  test("the main menu leads to the skins, Preferences and About", () {
    final main = menus.items(ClassicMenu.main);

    item(main, text.skins).onSelected!();
    item(main, text.preferences).onSelected!();
    item(main, text.aboutAmpedTitle).onSelected!();

    expect(shown, ["skins", "preferences", "about"]);
  });

  test("the main menu offers Buy Me a Coffee below About", () {
    offersCoffee = true;

    final main = menus.items(ClassicMenu.main);

    expect(main.last.label, text.buyMeACoffee);
    expect(main[main.length - 2].label, text.aboutAmpedTitle);
    main.last.onSelected!();
    expect(shown, ["coffee"]);
  });

  test("a copy from the store is not asked for a coffee", () {
    final labels = menus.items(ClassicMenu.main).map((i) => i.label);

    expect(labels, isNot(contains(text.buyMeACoffee)));
  });

  test("with no track picked the track menu cannot play, remove or crop", () {
    final track = menus.trackMenu();

    expect(item(track, text.playItems).onSelected, isNull);
    expect(item(track, text.removeItems).onSelected, isNull);
    expect(item(track, text.cropFiles).onSelected, isNull);
  });

  test("the track menu keeps the radio streams picked as favorites", () async {
    await player.playlist.add(["/a.mp3", "http://radio.test/live"]);
    player.playlist.select({0});
    expect(
      menus.trackMenu().map((i) => i.label),
      isNot(contains("Keep as a favorite")),
    );
    player.playlist.select({1});
    expect(menus.trackMenu().last.label, "Keep as a favorite");
    menus.trackMenu().last.onSelected!();
    expect(kept, ["http://radio.test/live"]);
  });

  test("the main menu ends with the feature guide above About", () {
    final main = menus.items(ClassicMenu.main);

    expect(main.last.label, text.aboutAmpedTitle);
    final guide = main[main.length - 2];
    expect(guide.label, text.mobileShowFeatureGuide);
    guide.onSelected!();
    expect(shown, ["guide"]);
  });

  test(
    "the track menu offers item information for the picked tracks",
    () async {
      await player.playlist.add(["http://a.example/a", "http://a.example/b"]);
      player.playlist.select({1, 0});

      final info = item(menus.trackMenu(), text.viewItemInfo(2));
      info.onSelected!();

      expect(shown, ["item info [http://a.example/a, http://a.example/b]"]);
    },
  );

  test("rebuilding the titles of an empty playlist says it is empty", () {
    menus.rebuildTitles();

    expect(messages, [text.mobilePlaylistEmpty]);
  });

  test("the main and sort menus have an icon for each of their items", () {
    final main = menus.items(ClassicMenu.main);
    for (final entry in main.where((entry) => entry.label.isNotEmpty)) {
      expect(menus.mainIcons, contains(entry.label));
    }
    expect(menus.sortIcons, contains(text.sortByTitle));
  });
}

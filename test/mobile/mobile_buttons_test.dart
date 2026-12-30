import "dart:async";

import "package:amped/src/mobile/mobile_file_info.dart";
import "package:amped/src/mobile/mobile_menu_sheet.dart";
import "package:amped/src/mobile/mobile_services.dart";
import "package:amped/src/mobile/mobile_shell.dart";
import "package:amped/src/player/audio_engine.dart" show AudioEngine;
import "package:amped/src/player/player_assembly.dart";
import "package:amped_classic_skin/amped_classic_skin.dart";
import "package:amped_core/amped_core.dart";
import "package:amped_file_info/amped_file_info.dart";
import "package:amped_l10n/amped_l10n.dart";
import "package:amped_library/amped_library.dart";
import "package:amped_platform_ui/amped_platform_ui.dart";
import "package:amped_skin/amped_skin.dart";
import "package:amped_skins/amped_skins.dart";
import "package:amped_storage/amped_storage.dart";
import "package:amped_tags/amped_tags.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";

import "test_persistence.dart";

KeyValueStore settings = MemoryKeyValueStore();

class _Skins extends ChangeNotifier implements SkinManager {
  @override
  void followShades(bool Function(SkinWindow window) isShaded) {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Credentials implements RemoteCredentialStore {
  @override
  Future<RemoteLogin?> read(String server) async => null;
  @override
  Future<void> write(String server, RemoteLogin login) async {}
  @override
  Future<void> delete(String server) async {}
}

void main() {
  late MobileShell shell;
  late AppLocalizations text;
  final fileInfoText = lookupFileInfoLocalizations(const Locale("en"));

  setUp(() async {
    if (Injector.instance.isRegistered<KeyValueStore>()) {
      await Injector.instance.unregister<KeyValueStore>();
    }
    Injector.instance.registerSingleton<KeyValueStore>(MemoryKeyValueStore());
    settings = MemoryKeyValueStore();
    text = await AppLocalizations.delegate.load(const Locale("en"));
    final phonePlayer = PlayerAssembly.create(
      store: MemoryKeyValueStore(),
      engine: AudioEngine(),
    );
    MobileServices.register(
      player: phonePlayer,
      sources: LibrarySourceManager(
        store: settings,
        local: MediaLibrary(),
        credentials: _Credentials(),
      ),
    );
    shell = MobileShell(
      player: phonePlayer,
      skins: _Skins(),
      localizations: text,
      persistence: scratchPersistence(phonePlayer),
    );
  });

  Future<void> pump(WidgetTester tester, {Widget? home}) async {
    tester.view.physicalSize = const Size(375, 700);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        navigatorKey: shell.navigatorKey,
        scaffoldMessengerKey: shell.messengerKey,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: home ?? const Scaffold(),
      ),
    );
  }

  /// Every menu the playlist's buttons open must have something to tap.
  test("no playlist button opens an empty menu", () {
    for (final menu in [
      ClassicMenu.playlistAdd,
      ClassicMenu.playlistRemove,
      ClassicMenu.playlistRemoveMisc,
      ClassicMenu.playlistSelect,
      ClassicMenu.playlistMisc,
      ClassicMenu.playlistFileInfo,
      ClassicMenu.playlistSort,
      ClassicMenu.playlistMiscOptions,
      ClassicMenu.playlistList,
    ]) {
      expect(
        touchMenuItems(shell.menuItems(menu)),
        isNotEmpty,
        reason: "$menu",
      );
    }
    // The MISC button keeps all three of its submenus.
    expect(
      touchMenuItems(shell.menuItems(ClassicMenu.playlistMisc)),
      hasLength(3),
    );
  });

  testWidgets("every sort list entry has an icon of its own", (tester) async {
    await pump(tester);
    shell.showMenu(ClassicMenu.playlistSort, null);
    await tester.pumpAndSettle();
    final rows = tester.widgetList<ListTile>(find.byType(ListTile));
    expect(rows, hasLength(8));
    expect({
      for (final row in rows) (row.leading! as PlatformGlyph).icon,
    }, hasLength(8));
  });

  testWidgets("File info shows what is known of a stream", (tester) async {
    await pump(tester);
    await tester.runAsync(
      () => shell.player.playlist.add(["http://radio.example/live"]),
    );
    // With nothing picked, it is about the current entry.
    touchMenuItems(
      shell.menuItems(ClassicMenu.playlistFileInfo),
    ).single.onSelected!();
    await tester.pumpAndSettle();
    expect(find.byType(MobileTrackDetails), findsOneWidget);
    expect(find.text("http://radio.example/live"), findsOneWidget);
    await tester.tap(find.text(text.close));
    await tester.pumpAndSettle();
    expect(find.byType(MobileTrackDetails), findsNothing);
  });

  testWidgets("MISC has File info as one item, with no menu behind it", (
    tester,
  ) async {
    await pump(tester);
    final misc = shell.menuItems(ClassicMenu.playlistMisc);
    final info = misc.firstWhere((i) => i.label == text.fileInfoEllipsis);
    expect(info.children, isEmpty);
    expect(info.onSelected, isNotNull);
  });

  testWidgets("File info of several streams goes through them in turn", (
    tester,
  ) async {
    await pump(tester);
    await tester.runAsync(
      () => shell.player.playlist.add([
        "http://radio.example/one",
        "http://radio.example/two",
      ]),
    );
    shell.player.playlist.selectAll();
    unawaited(shell.showSelectedFileInfo());
    await tester.pumpAndSettle();
    expect(find.text(text.mobileFileInfoProgress(1, 2)), findsOneWidget);
    await tester.tap(find.text(text.mobileFileInfoNext));
    await tester.pumpAndSettle();
    expect(find.text(text.mobileFileInfoProgress(2, 2)), findsOneWidget);
    await tester.tap(find.text(text.close));
    await tester.pumpAndSettle();
    expect(find.byType(MobileTrackDetails), findsNothing);
  });

  testWidgets("File info with an empty playlist says so", (tester) async {
    await pump(tester);
    touchMenuItems(
      shell.menuItems(ClassicMenu.playlistFileInfo),
    ).single.onSelected!();
    await tester.pump();
    expect(find.text(text.mobilePlaylistEmpty), findsOneWidget);
  });

  testWidgets("a double tap on the song title opens a file's info", (
    tester,
  ) async {
    await pump(tester);
    await tester.runAsync(
      () => shell.player.playlist.add(["/no/such/song.mp3"]),
    );
    shell.showFileInfo();
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.byType(MobileFileInfoPage), findsOneWidget);
  });

  testWidgets("the File Info page fits a phone", (tester) async {
    const tags = FileTags(
      format: TagFormat.mp3,
      tagTypes: ["ID3v2"],
      fields: {TagField.title: "Song"},
      raw: [TagEntry("TIT2", "Song")],
      editable: {TagField.title},
      stream: StreamInfo(fileSize: 1234, sampleRate: 44100, channels: 2),
    );
    await pump(
      tester,
      home: MobileFileInfoPage(
        shell: shell,
        path: "/music/a.mp3",
        read: (_) async => tags,
        readPictures: (_) async => const FilePictures([], editable: true),
        readBook: (_) async => null,
      ),
    );
    await tester.pumpAndSettle();
    for (final tab in [
      fileInfoText.basicInfo,
      fileInfoText.advancedTab,
      fileInfoText.artworkTab,
      fileInfoText.id3v1Tab,
      fileInfoText.id3v2Tab,
    ]) {
      await tester.tap(find.widgetWithText(PlatformTab, tab));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: tab);
    }
    // There is no "Save As" picker on a phone.
    await tester.tap(find.widgetWithText(PlatformTab, fileInfoText.artworkTab));
    await tester.pumpAndSettle();
    expect(find.text(fileInfoText.uploadArtwork), findsOneWidget);
  });
}

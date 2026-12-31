import "dart:io";

import "package:amped/src/app/preferences_screen.dart";
import "package:amped/src/features/preferences/screens/preferences_sidebar.dart";
import "package:amped/src/mobile/mobile_preferences_page.dart";
import "package:amped/src/mobile/mobile_services.dart";
import "package:amped/src/mobile/mobile_shell.dart";
import "package:amped/src/mobile/mobile_sources_page.dart";
import "package:amped/src/player/audio_engine.dart";
import "package:amped/src/player/player_assembly.dart";
import "package:amped_classic_skin/amped_classic_skin.dart";
import "package:amped_core/amped_core.dart";
import "package:amped_downloads/amped_downloads.dart";
import "package:amped_general_preferences/amped_general_preferences.dart";
import "package:amped_l10n/amped_l10n.dart";
import "package:amped_library/amped_library.dart";
import "package:amped_library_browser/amped_library_browser.dart";
import "package:amped_platform_ui/amped_platform_ui.dart";
import "package:amped_playback_preferences/amped_playback_preferences.dart";
import "package:amped_preferences/amped_preferences.dart";
import "package:amped_remote_sources/amped_remote_sources.dart";
import "package:amped_shared_ui/amped_shared_ui.dart";
import "package:amped_skin/amped_skin.dart";
import "package:amped_skins/amped_skins.dart";
import "package:amped_storage/amped_storage.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";

import "test_persistence.dart";

class _Skins extends ChangeNotifier implements SkinManager {
  _Skins(this.current);

  @override
  Skin current;

  void show(Skin skin) {
    current = skin;
    notifyListeners();
  }

  @override
  SkinInfo get active => current.info;

  @override
  void followShades(bool Function(SkinWindow window) isShaded) =>
      current.followShades(isShaded);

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
  final playbackText = lookupPlaybackPreferencesLocalizations(
    const Locale("en"),
  );
  final libraryText = lookupLibraryBrowserLocalizations(const Locale("en"));
  final generalText = lookupGeneralPreferencesLocalizations(const Locale("en"));
  late MobileShell shell;
  late AppLocalizations text;

  setUp(() async {
    if (Injector.instance.isRegistered<KeyValueStore>()) {
      await Injector.instance.unregister<KeyValueStore>();
    }
    Injector.instance.registerSingleton<KeyValueStore>(MemoryKeyValueStore());
    text = await AppLocalizations.delegate.load(const Locale("en"));
    final player = PlayerAssembly.create(
      store: MemoryKeyValueStore(),
      engine: AudioEngine(),
    );
    final sources = LibrarySourceManager(
      store: MemoryKeyValueStore(),
      local: MediaLibrary(),
      credentials: _Credentials(),
    );
    if (Injector.instance.isRegistered<DownloadManager>()) {
      await Injector.instance.unregister<DownloadManager>();
    }
    Injector.instance.registerSingleton<DownloadManager>(
      DownloadManager(
        store: MemoryKeyValueStore(),
        directory: () async => Directory.systemTemp,
        urlOf: sources.resolve,
      ),
    );
    MobileServices.register(player: player, sources: sources);
    shell = MobileShell(
      player: player,
      skins: _Skins(
        ClassicSkin(const SkinInfo(name: "Base"), await loadBaseSkin()),
      ),
      localizations: text,
      persistence: scratchPersistence(player),
    );
  });

  // The tests of the headers count on how tall General is, so they run where
  // there are no home widgets, in Android's look.
  final withoutHomeWidgets = TargetPlatformVariant.only(TargetPlatform.fuchsia);

  Future<void> pump(WidgetTester tester, double width) async {
    // Tall enough that the second section starts within reach of General's.
    tester.view.physicalSize = Size(width, 1100);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        navigatorKey: shell.navigatorKey,
        scaffoldMessengerKey: shell.messengerKey,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: MobilePreferencesPage(shell: shell),
      ),
    );
    await tester.pump();
  }

  test(
    "the phone's pages are General, Media Library with Media Sources under "
    "it, Audio, Downloads and Backup, with no video, notifications, tray or "
    "updates",
    () {
      final pages = [for (final spec in shell.preferencePages.pages) spec.page];

      expect(pages, [
        generalPage,
        mediaLibraryPage,
        mediaSourcesPreferences,
        audioPage,
        downloadsPreferences,
        backupPage,
      ]);
      expect(shell.preferencePages.depthOf(mediaSourcesPreferences), 1);
      expect(shell.preferences.page, generalPage);
    },
  );

  test("the phone's Audio groups are the desktop's, from the same builder", () {
    final groups = audioPreferences(
      settings: shell.player,
      localizations: text,
    );

    expect(groups.map((group) => group.id), [
      "audiobooksAndPodcasts",
      "playback",
    ]);
    expect(
      groups.expand((group) => group.items).map((item) => item.id),
      ["autoResume", "crossfade", "keepPitch", "timeRemaining", "actualTime"],
    );
  });

  /// The header over the list, and its button.
  final overlay = find.byKey(const ValueKey("preferences-header"));
  final button = find.byType(PopupMenuButton<PreferencesPage>);

  /// The names the header over the list shows: one, or two while the next
  /// section's is arriving.
  Finder header(String title) =>
      find.descendant(of: overlay, matching: find.text(title));

  /// The name of the section at the top of the list.
  String pinned(WidgetTester tester) {
    final names = find.descendant(of: overlay, matching: find.byType(Text));
    return tester.widget<Text>(names.first).data!;
  }

  Finder entry(String title) => find.widgetWithText(
    PlatformPopupMenuItem<PreferencesPage>,
    title,
  );

  testWidgets("narrow, it is one flat list, each section under its own "
      "header", (tester) async {
    await pump(tester, 400);

    expect(find.byType(PreferencesSidebar), findsNothing);
    expect(find.byType(ChoiceChip), findsNothing);
    // General's section is first, and its header is the one pinned.
    expect(header(generalText.generalPreferencesTitle), findsOneWidget);
    expect(find.text(generalText.themeLabel), findsOneWidget);
    expect(find.text(generalText.generalPreferencesHint), findsOneWidget);
  });

  testWidgets("General offers the home widgets' style on Android", (
    tester,
  ) async {
    await pump(tester, 400);
    expect(find.text(text.homeWidgetGroup), findsOneWidget);
    expect(find.text(text.homeWidgetStyleSystem), findsOneWidget);
  }, variant: TargetPlatformVariant.only(TargetPlatform.android));

  testWidgets("and not on iOS, which has none yet", (tester) async {
    await pump(tester, 400);
    expect(find.text(text.homeWidgetGroup), findsNothing);
  }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

  testWidgets("the header stays while its section scrolls, and the next "
      "section's takes its place", (tester) async {
    await pump(tester, 400);

    await tester.tap(button);
    await tester.pumpAndSettle();
    await tester.tap(entry(libraryText.mediaLibraryPreferences));
    await tester.pumpAndSettle();
    // Well into the section, past its own name.
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -300));
    await tester.pumpAndSettle();
    expect(pinned(tester), libraryText.mediaLibraryPreferences);

    await tester.drag(find.byType(CustomScrollView), const Offset(0, 6000));
    await tester.pumpAndSettle();
    expect(pinned(tester), generalText.generalPreferencesTitle);
  });

  testWidgets("narrow, the sources are the first thing in the Media Library "
      "section", (tester) async {
    await pump(tester, 400);

    await tester.tap(button);
    await tester.pumpAndSettle();
    expect(entry(text.libraryMediaSources), findsNothing);
    await tester.tap(entry(libraryText.mediaLibraryPreferences));
    await tester.pumpAndSettle();

    final sources = tester.getTopLeft(find.text(text.mobileManageSources)).dy;
    expect(sources, greaterThan(tester.getBottomLeft(overlay).dy));
    final groups = find.byType(MobilePreferencesGroupView).evaluate();
    final ids = [
      for (final element in groups)
        (element.widget as MobilePreferencesGroupView).group.id,
    ];
    final libraryIds = mediaLibraryPreferences(
      settings: () => const LibraryViewSettings(),
      onChange: (_) {},
      localizations: text,
      platform: PreferencePlatform.mobile,
    ).map((group) => group.id);
    expect(ids, containsAllInOrder(["sources", libraryIds.first]));
  }, variant: withoutHomeWidgets);

  testWidgets("the one header over the list is the button; the other "
      "sections' names are plain", (tester) async {
    await pump(tester, 400);

    // General's, over the list. Media Library's is further down, in the flow.
    expect(button, findsOneWidget);
    expect(header(generalText.generalPreferencesTitle), findsOneWidget);
    expect(header(libraryText.mediaLibraryPreferences), findsNothing);
    expect(find.text(libraryText.mediaLibraryPreferences), findsOneWidget);
    expect(find.byIcon(Icons.unfold_more), findsOneWidget);

    await tester.tap(button);
    await tester.pumpAndSettle();
    await tester.tap(entry(playbackText.audio));
    await tester.pumpAndSettle();
    // Still the one button, now for Audio.
    expect(button, findsOneWidget);
    expect(header(playbackText.audio), findsOneWidget);
    expect(find.byIcon(Icons.unfold_more), findsOneWidget);
  }, variant: withoutHomeWidgets);

  testWidgets("the next section's name pushes the old one out of the header "
      "as it arrives, and not before", (tester) async {
    await pump(tester, 400);

    // Scroll until Media Library's name is just under the header.
    final top = tester.getTopLeft(overlay).dy;
    final ahead = tester.getTopLeft(
      find.text(libraryText.mediaLibraryPreferences),
    );
    final position = tester
        .state<ScrollableState>(find.byType(Scrollable).first)
        .position;
    position.jumpTo(ahead.dy - top - 50);
    await tester.pump();
    await tester.pump();
    // Both names are in the header while the change is made, and the old
    // one has gone up and out as far as the new one has come up.
    expect(header(generalText.generalPreferencesTitle), findsOneWidget);
    expect(header(libraryText.mediaLibraryPreferences), findsOneWidget);
    final old = tester
        .getTopLeft(header(generalText.generalPreferencesTitle))
        .dy;
    final arriving = tester
        .getTopLeft(header(libraryText.mediaLibraryPreferences))
        .dy;
    expect(old, lessThan(arriving));
    expect(arriving - old, closeTo(56, 1));
    // The name in the list steps aside: there is one, not two.
    final inline = find.byWidgetPredicate(
      (widget) =>
          widget is Opacity &&
          widget.opacity == 0 &&
          find
              .descendant(
                of: find.byWidget(widget),
                matching: find.text(libraryText.mediaLibraryPreferences),
              )
              .evaluate()
              .isNotEmpty,
    );
    expect(inline, findsOneWidget);
  }, variant: withoutHomeWidgets);

  testWidgets("the old name does not move until the next one reaches it", (
    tester,
  ) async {
    await pump(tester, 400);

    final top = tester.getTopLeft(overlay).dy;
    final ahead = tester.getTopLeft(
      find.text(libraryText.mediaLibraryPreferences),
    );
    final rest = tester.getTopLeft(header(generalText.generalPreferencesTitle));
    final position = tester
        .state<ScrollableState>(find.byType(Scrollable).first)
        .position;
    // The next name is in view of the header, but a little way off.
    position.jumpTo(ahead.dy - top - 60 - 20);
    await tester.pump();
    await tester.pump();
    expect(header(libraryText.mediaLibraryPreferences), findsOneWidget);
    expect(
      tester.getTopLeft(header(generalText.generalPreferencesTitle)),
      rest,
    );
  }, variant: withoutHomeWidgets);

  testWidgets("the header takes the next name up exactly where the list had "
      "it", (tester) async {
    await pump(tester, 400);

    final top = tester.getTopLeft(overlay).dy;
    final ahead = tester.getTopLeft(
      find.text(libraryText.mediaLibraryPreferences),
    );
    final position = tester
        .state<ScrollableState>(find.byType(Scrollable).first)
        .position;
    // As the header starts to draw it, then further in.
    for (final distance in [100.0, 78.0, 60.0, 40.0]) {
      position.jumpTo(ahead.dy - top - distance);
      await tester.pump();
      await tester.pump();
      final both = find.text(libraryText.mediaLibraryPreferences);
      expect(both, findsNWidgets(2));
      final inList = tester.getTopLeft(both.first);
      final inHeader = tester.getTopLeft(both.last);
      expect(inHeader.dy, closeTo(inList.dy, 0.5));
      // Its step in toward the pill is gradual: at the start, no step at all.
      if (distance == 100.0) expect(inHeader.dx, closeTo(inList.dx, 4));
    }
  }, variant: withoutHomeWidgets);

  testWidgets("the header opens a menu of the other sections, each with its "
      "icon, as wide as the header", (tester) async {
    await pump(tester, 400);

    await tester.tap(button);
    await tester.pumpAndSettle();
    // Not the section the header is for: it is already the title.
    expect(entry(generalText.generalPreferencesTitle), findsNothing);
    expect(entry(libraryText.mediaLibraryPreferences), findsOneWidget);
    expect(entry(playbackText.audio), findsOneWidget);
    for (final title in [
      libraryText.mediaLibraryPreferences,
      playbackText.audio,
    ]) {
      expect(
        find.descendant(of: entry(title), matching: find.byType(Icon)),
        findsOneWidget,
      );
    }
    // Under the header, across the width of its row.
    final menu = tester.getSize(entry(libraryText.mediaLibraryPreferences));
    expect(menu.width, closeTo(400 - 32, 1));
  });

  testWidgets("the header button, and so its splash, is the pill alone", (
    tester,
  ) async {
    await pump(tester, 400);

    final button = find.byType(PopupMenuButton<PreferencesPage>).first;
    final size = tester.getSize(button);
    // The room around the pill is not part of the button.
    expect(size.width, closeTo(400 - 32, 1));
    expect(size.height, 48);
    final ink = tester.widget<InkWell>(
      find.descendant(of: button, matching: find.byType(InkWell)).first,
    );
    expect(ink.borderRadius, BorderRadius.circular(16));
  });

  testWidgets("picking a section from the menu scrolls to it", (tester) async {
    await pump(tester, 400);

    await tester.tap(button);
    await tester.pumpAndSettle();
    await tester.tap(entry(libraryText.mediaLibraryPreferences));
    await tester.pumpAndSettle();

    // Its name is at the top, in the header.
    expect(pinned(tester), libraryText.mediaLibraryPreferences);
  });

  testWidgets("the last section is scrolled to as far as the list goes, "
      "with no room added after it", (tester) async {
    await pump(tester, 400);

    await tester.tap(button);
    await tester.pumpAndSettle();
    await tester.tap(entry(libraryText.mediaLibraryPreferences));
    await tester.pumpAndSettle();

    final position = tester
        .state<ScrollableState>(find.byType(Scrollable).first)
        .position;
    expect(position.pixels, lessThanOrEqualTo(position.maxScrollExtent));
    expect(pinned(tester), libraryText.mediaLibraryPreferences);
  });

  testWidgets("the sidebar layout starts at 840, not before", (tester) async {
    await pump(tester, 839);
    expect(find.byType(PreferencesSidebar), findsNothing);
    expect(find.byType(CustomScrollView), findsOneWidget);

    await pump(tester, 840);
    await tester.pump();
    expect(find.byType(PreferencesSidebar), findsOneWidget);
    expect(find.byType(CustomScrollView), findsNothing);
    expect(find.byType(PreferencesScreen), findsOneWidget);
    // It opens on General, the first page.
    expect(find.text(generalText.themeLabel), findsOneWidget);
  });

  testWidgets("a download switch shows its new state as soon as it is tapped", (
    tester,
  ) async {
    final settings = DownloadSettings(MemoryKeyValueStore());
    shell.sources.downloadSettings = settings;
    await pump(tester, 500);
    final tile = find.widgetWithText(
      PlatformSwitchListTile,
      "Download on Wi-Fi only",
      skipOffstage: false,
    );
    await tester.scrollUntilVisible(
      tile,
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.ensureVisible(tile);
    await tester.pumpAndSettle();
    await tester.tap(tile);
    await tester.pumpAndSettle();

    expect(settings.wifiOnly, isTrue);
    expect(tester.widget<PlatformSwitchListTile>(tile).value, isTrue);
  });

  testWidgets("on iOS the narrow list's menus aren't Material's", (
    tester,
  ) async {
    shell.sources.downloadSettings = DownloadSettings(MemoryKeyValueStore());
    await pump(tester, 500);
    final limit = find.byKey(
      const ValueKey(("select", "downloadLimit")),
      skipOffstage: false,
    );
    await tester.scrollUntilVisible(
      limit,
      300,
      scrollable: find.byType(Scrollable).first,
    );

    expect(
      find.descendant(of: limit, matching: find.byType(DropdownButton<int>)),
      findsNothing,
    );
  }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

  group("rotating to a wide screen on the Media Sources' own page", () {
    Future<void> open(WidgetTester tester, {required bool preferences}) async {
      tester.view.physicalSize = const Size(500, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          navigatorKey: shell.navigatorKey,
          scaffoldMessengerKey: shell.messengerKey,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const Scaffold(),
        ),
      );
      if (preferences) shell.showPreferences();
      await tester.pumpAndSettle();
      shell.navigator.open(AppDestination.mediaSources);
      await tester.pumpAndSettle();
    }

    Future<void> widen(WidgetTester tester) async {
      tester.view.physicalSize = const Size(1200, 900);
      await tester.pumpAndSettle();
    }

    final sheet = find.byKey(const ValueKey("source-kind-sheet"));

    for (final preferences in [true, false]) {
      testWidgets(
        "picking a kind becomes the sheet over the Preferences"
        "${preferences ? "" : ", opened for it"}",
        (tester) async {
          await open(tester, preferences: preferences);
          await widen(tester);

          expect(find.byType(MobileSourcesPage), findsNothing);
          expect(find.byType(MobilePreferencesPage), findsOneWidget);
          expect(sheet, findsOneWidget);
        },
      );
    }

    testWidgets("a form being filled in is left alone", (tester) async {
      await open(tester, preferences: true);
      await tester.tap(find.text("Jellyfin"));
      await tester.pumpAndSettle();
      await widen(tester);

      expect(find.byType(MobileSourcesPage), findsOneWidget);
      expect(sheet, findsNothing);
    });
  });

  testWidgets("wide, the Media Sources page holds the sources themselves, "
      "not a link to them", (tester) async {
    await pump(tester, 1000);
    await tester.pump();
    await tester.tap(
      find.descendant(
        of: find.byType(PreferencesSidebar),
        matching: find.text(text.libraryMediaSources),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(MobileSourcesView), findsOneWidget);
    expect(find.text(text.mobileManageSources), findsNothing);
  });

  testWidgets("a tablet's list is a readable column, not edge to edge", (
    tester,
  ) async {
    await pump(tester, 800);

    expect(
      tester.getSize(find.byType(MobilePreferencesGroupView).first).width,
      lessThanOrEqualTo(maxContentWidth),
    );
  });

  for (final width in [400.0, 1000.0]) {
    testWidgets("at $width, nothing is under an inset at the side", (
      tester,
    ) async {
      tester.view
        ..padding = const FakeViewPadding(right: 80, bottom: 34)
        ..viewPadding = const FakeViewPadding(right: 80, bottom: 34);
      addTearDown(tester.view.resetPadding);
      addTearDown(tester.view.resetViewPadding);
      await pump(tester, width);

      // Whatever the page shows ends before the inset.
      final scope = find.byType(PlatformScaffold).last;
      expect(
        tester
            .getTopRight(
              find.descendant(
                of: scope,
                matching: find.byType(
                  width < 840 ? CustomScrollView : PreferencesScreen,
                ),
              ),
            )
            .dx,
        lessThanOrEqualTo(width - 80),
      );
    });
  }
}

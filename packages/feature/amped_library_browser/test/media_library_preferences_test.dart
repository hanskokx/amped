import "package:amped_core/amped_core.dart";
import "package:amped_l10n/amped_l10n.dart";
import "package:amped_library/amped_library.dart";
import "package:amped_library_browser/amped_library_browser.dart";
import "package:amped_library_browser/src/screens/library_view_columns.dart";
import "package:amped_library_browser/src/screens/library_view_toolbar.dart";
import "package:amped_library_browser/src/screens/media_library_page.dart";
import "package:amped_preferences/amped_preferences.dart";
import "package:amped_remote_sources/amped_remote_sources.dart";
import "package:amped_storage/amped_storage.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";
import "package:shared_preferences/shared_preferences.dart";

KeyValueStore settings = MemoryKeyValueStore();

class _NoCredentials implements RemoteCredentialStore {
  @override
  Future<RemoteLogin?> read(String server) async => null;

  @override
  Future<void> write(String server, RemoteLogin login) async {}

  @override
  Future<void> delete(String server) async {}
}

Widget _app(Widget page) => MaterialApp(
  localizationsDelegates: const [
    ...AppLocalizations.localizationsDelegates,
    LibraryBrowserLocalizations.delegate,
    RemoteSourcesLocalizations.delegate,
  ],
  supportedLocales: AppLocalizations.supportedLocales,
  home: Scaffold(body: page),
);

void main() {
  final l = lookupAppLocalizations(const Locale("en"));
  final l10n = lookupLibraryBrowserLocalizations(const Locale("en"));
  final rs = lookupRemoteSourcesLocalizations(const Locale("en"));

  group("Media Library preferences", () {
    late LibraryViewSettings settings;
    late ValueNotifier<int> changes;

    Future<void> pump(WidgetTester tester) {
      tester.view.physicalSize = const Size(800, 1600);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      return tester.pumpWidget(
        _app(
          MediaLibraryPage(
            changes: changes,
            settings: () => settings,
            onChange: (edit) {
              settings = edit(settings);
              changes.value++;
            },
          ),
        ),
      );
    }

    setUp(() {
      settings = const LibraryViewSettings();
      changes = ValueNotifier(0);
    });

    /// Scrolls [target] into view and lets the scroll land, so a tap that
    /// follows hits it where it now is.
    Future<void> reveal(WidgetTester tester, Finder target) async {
      await tester.ensureVisible(target);
      await tester.pump();
    }

    /// Picks [choice] from the drop-down of the setting [id].
    Future<void> pick(WidgetTester tester, String id, String choice) async {
      final menu = find.byKey(ValueKey(("select", id)));
      await reveal(tester, menu);
      await tester.tap(menu);
      await tester.pumpAndSettle();
      await tester.tap(find.text(choice).last);
      await tester.pumpAndSettle();
    }

    testWidgets("lists the sorting and filtering of each kind of media", (
      tester,
    ) async {
      await pump(tester);
      expect(find.text(l10n.mediaLibraryPreferences), findsOneWidget);
      for (final heading in [
        l10n.mediaLibraryPrefsVideos,
        l10n.mediaLibraryPrefsMusic,
        l10n.audiobooksAndPodcasts,
      ]) {
        expect(find.text(heading), findsOneWidget, reason: heading);
      }
      // The usual: videos by name, all of them, music as the library has it.
      expect(find.text(l10n.mlVideoSortName), findsOneWidget);
      expect(find.text(l10n.mlVideoFilterAll), findsOneWidget);
      expect(find.text(l10n.mediaLibraryPrefsAsLibrary), findsOneWidget);
      expect(find.text(l10n.mediaLibraryPrefsBookDefault), findsOneWidget);
    });

    testWidgets(
      "picking how videos are sorted and shown changes the settings",
      (tester) async {
        await pump(tester);
        await pick(tester, "videoSort", l10n.mlVideoSortAdded);
        expect(settings.videoSort, VideoSort.added);
        await pick(tester, "videoFilter", l10n.mlVideoFilterUnwatched);
        expect(settings.videoFilter, VideoFilter.unwatched);
        expect(changes.value, 2);
      },
    );

    testWidgets("the switches hide what was watched or listened to", (
      tester,
    ) async {
      await pump(tester);
      await tester.tap(find.text(l10n.mlHideWatched));
      await tester.pump();
      expect(settings.hideWatched, isTrue);
      await reveal(tester, find.text(l10n.mlHideListened));
      await tester.tap(find.text(l10n.mlHideListened));
      await tester.pump();
      expect(settings.hideListened, isTrue);
      await tester.tap(find.text(l10n.mlHideListened));
      await tester.pump();
      expect(settings.hideListened, isFalse);
    });

    testWidgets("the music option parses collaborators", (tester) async {
      await pump(tester);
      expect(find.text(l10n.mediaLibraryPrefsSplitAmpersands), findsNothing);
      expect(find.text(l10n.mediaLibraryPrefsHideGuestArtists), findsNothing);
      await reveal(tester, find.text(l10n.mediaLibraryPrefsParseCollaborators));
      await tester.tap(find.text(l10n.mediaLibraryPrefsParseCollaborators));
      await tester.pump();
      expect(settings.parseCollaborators, isTrue);
      expect(find.text(l10n.mediaLibraryPrefsSplitAmpersands), findsOneWidget);
      await reveal(tester, find.text(l10n.mediaLibraryPrefsSplitAmpersands));
      await tester.tap(find.text(l10n.mediaLibraryPrefsSplitAmpersands));
      await tester.pump();
      expect(settings.splitAmpersands, isTrue);
      await reveal(tester, find.text(l10n.mediaLibraryPrefsHideGuestArtists));
      await tester.tap(find.text(l10n.mediaLibraryPrefsHideGuestArtists));
      await tester.pump();
      expect(settings.hideGuestArtists, isTrue);
      await reveal(tester, find.text(l10n.mediaLibraryPrefsParseCollaborators));
      await tester.tap(find.text(l10n.mediaLibraryPrefsParseCollaborators));
      await tester.pump();
      expect(find.text(l10n.mediaLibraryPrefsSplitAmpersands), findsNothing);
    });

    testWidgets("artist names are verified only when asked for", (
      tester,
    ) async {
      final check = ArtistCheck(
        lookup: (_) async => const Result.ok(true),
        store: () => null,
      );
      ArtistCheck.shared = check;
      addTearDown(() => ArtistCheck.shared = null);
      await pump(tester);
      final label = find.text(l10n.mediaLibraryPrefsVerifyArtists);
      expect(label, findsNothing);
      settings = settings.copyWith(parseCollaborators: true);
      changes.value++;
      await tester.pump();
      expect(settings.verifyArtists, isFalse);
      await reveal(tester, label);
      await tester.tap(label);
      await tester.pump();
      expect(settings.verifyArtists, isTrue);
      expect(check.enabled, isTrue);
      await tester.tap(label);
      await tester.pump();
      expect(check.enabled, isFalse);
      await tester.tap(label);
      await tester.pump();
      final parse = find.text(l10n.mediaLibraryPrefsParseCollaborators);
      await reveal(tester, parse);
      await tester.tap(parse);
      await tester.pump();
      expect(check.enabled, isFalse);
    });

    testWidgets("music is sorted by a column, or as the library has it", (
      tester,
    ) async {
      await pump(tester);
      await pick(tester, "musicSort", l10n.mlColumnGenre);
      expect(settings.musicSortColumn, LibraryColumn.genre);
      await pick(tester, "musicSort", l10n.mediaLibraryPrefsAsLibrary);
      expect(settings.musicSortColumn, isNull);
      // The direction is kept apart from the column.
      final order = find.byKey(const ValueKey(("order", "musicSort")));
      await reveal(tester, order);
      await tester.tap(order);
      await tester.pump();
      expect(settings.musicSortAscending, isFalse);
      await tester.tap(order);
      await tester.pump();
      expect(settings.musicSortAscending, isTrue);
    });

    testWidgets("shows what the library was left with", (tester) async {
      settings = const LibraryViewSettings(
        videoSort: VideoSort.watched,
        hideWatched: true,
        musicSortColumn: LibraryColumn.artist,
      );
      await pump(tester);
      expect(find.text(l10n.mlVideoSortWatched), findsOneWidget);
      expect(find.text(l10n.mlColumnArtist), findsOneWidget);
      final hide = tester.widget<CheckboxListTile>(
        find.widgetWithText(CheckboxListTile, l10n.mlHideWatched),
      );
      expect(hide.value, isTrue);
    });

    testWidgets("takes up a change made elsewhere", (tester) async {
      await pump(tester);
      settings = settings.copyWith(videoSort: VideoSort.aired);
      changes.value++;
      await tester.pump();
      expect(find.text(l10n.mlVideoSortAired), findsOneWidget);
    });

    testWidgets("the page opens with a header matching its spec", (
      tester,
    ) async {
      await pump(tester);

      final spec = mediaLibraryPageSpec(
        changes: changes,
        settings: () => settings,
        onChange: (_) {},
      );
      final header = tester.widget<PreferencesPageHeader>(
        find.byType(PreferencesPageHeader),
      );
      expect(header.icon, spec.icon);
      expect(header.text, spec.title(l));
      expect(
        tester.getTopLeft(find.byType(PreferencesPageHeader)).dy,
        lessThan(tester.getTopLeft(find.byType(PreferencesGroup).first).dy),
      );
    });

    test("podcasts and audiobooks are sorted under their own labels", () {
      final groups = mediaLibraryPreferences(
        settings: () => settings,
        onChange: (_) {},
        localizations: l,
        platform: PreferencePlatform.desktop,
      );
      final items = groups
          .firstWhere((group) => group.id == "audiobooksAndPodcasts")
          .items;
      expect(
        items.whereType<PreferenceSelect<Object?>>().map((c) => c.label),
        [
          l10n.mediaLibraryPrefsSortPodcasts,
          l10n.mediaLibraryPrefsSortAudiobooks,
        ],
      );
    });

    test("splitting ampersands hangs off parsing collaborators", () {
      settings = const LibraryViewSettings(parseCollaborators: true);
      final music = mediaLibraryPreferences(
        settings: () => settings,
        onChange: (_) {},
        localizations: l,
        platform: PreferencePlatform.desktop,
      ).firstWhere((group) => group.id == "music");
      final split = music.items.firstWhere((i) => i.id == "splitAmpersands");
      expect((split as PreferenceToggle).indented, isTrue);
    });

    test("the builder groups the library's kinds, the videos desktop-only", () {
      List<PreferenceGroup> build(PreferencePlatform platform) =>
          mediaLibraryPreferences(
            settings: () => settings,
            onChange: (_) {},
            localizations: l,
            platform: platform,
          );

      expect(
        build(PreferencePlatform.desktop).map((group) => group.id),
        ["names", "videos", "music", "audiobooksAndPodcasts", "covers"],
      );
      // A phone has no video library to filter.
      expect(
        build(PreferencePlatform.mobile).map((group) => group.id),
        ["names", "music", "audiobooksAndPodcasts"],
      );
    });

    test("the page is a spec under its own key", () {
      final spec = mediaLibraryPageSpec(
        changes: changes,
        settings: () => settings,
        onChange: (_) {},
      );
      expect(spec.page, mediaLibraryPage);
      expect(mediaLibraryPage.name, "mediaLibrary");
      expect(spec.title(l), l10n.mediaLibraryPreferences);
      expect(spec.icon, Icons.library_music_outlined);
    });
  });

  test("the sorting is changed without losing what else was remembered", () {
    const before = LibraryViewSettings(
      sourceId: "plex",
      musicSortColumn: LibraryColumn.artist,
      bookSortColumn: LibraryColumn.title,
      treeWidth: 200,
    );
    final after = before.copyWith(
      clearMusicSort: true,
      videoFilter: VideoFilter.watching,
      hideListened: true,
    );
    expect(after.musicSortColumn, isNull);
    expect(after.bookSortColumn, LibraryColumn.title);
    expect(after.videoFilter, VideoFilter.watching);
    expect(after.hideListened, isTrue);
    expect(after.sourceId, "plex");
    expect(after.treeWidth, 200);
    expect(before.copyWith(clearBookSort: true).bookSortColumn, isNull);
  });

  test("collaborator parsing is saved and loaded", () async {
    final store = MemoryKeyValueStore();
    await const LibraryViewSettings(
      parseCollaborators: true,
      verifyArtists: true,
      splitAmpersands: true,
      hideGuestArtists: true,
    ).save(store);
    final loaded = LibraryViewSettings.load(store);
    expect(loaded.parseCollaborators, isTrue);
    expect(loaded.splitAmpersands, isTrue);
    expect(loaded.hideGuestArtists, isTrue);
  });

  group("Local Folder sources", () {
    late LibrarySourceManager sources;
    late List<String> folders;
    late int added;
    late List<String> removed;

    setUp(() {
      SharedPreferences.setMockInitialValues({});
      settings = MemoryKeyValueStore();
      sources = LibrarySourceManager(
        store: settings,
        local: MediaLibrary(readTags: (files) async => const []),
        credentials: _NoCredentials(),
      );
      folders = ["/Volumes/Music", "/Users/me/Podcasts"];
      added = 0;
      removed = [];
    });

    tearDown(() => sources.dispose());

    Future<void> pump(WidgetTester tester) => tester.pumpWidget(
      _app(
        RemoteSourcesView(
          sources: sources,
          folders: LocalFolders(
            paths: folders,
            onAdd: (_) => added++,
            onRemove: removed.add,
            kindOf: (_) => FolderKind.mixed,
            onSetKind: (_, _) {},
          ),
        ),
      ),
    );

    testWidgets("are listed by their name, with where they are", (
      tester,
    ) async {
      await pump(tester);
      expect(find.text("Music"), findsOneWidget);
      expect(find.text("/Volumes/Music"), findsOneWidget);
      expect(find.text("Podcasts"), findsOneWidget);
      expect(find.text(l.libraryMediaSources), findsOneWidget);
      // Nothing to remove from the list: it is done in a folder's settings.
      expect(find.byTooltip(l.libraryRemoveSource), findsNothing);
    });

    testWidgets("Local Folder is among the kinds of source to add", (
      tester,
    ) async {
      await pump(tester);
      await tester.tap(find.text(rs.libraryAddSource));
      await tester.pumpAndSettle();
      expect(find.text(rs.libraryLocalFolder), findsOneWidget);
      // Remote kinds follow it.
      expect(find.text("Plex"), findsOneWidget);

      await tester.tap(find.text(rs.libraryLocalFolder));
      await tester.pumpAndSettle();
      await tester.tap(find.text(rs.libraryFolderKindMusic));
      await tester.pumpAndSettle();
      // It asks for the folder, and is back at the list.
      expect(added, 1);
      expect(find.text("/Volumes/Music"), findsOneWidget);
    });

    testWidgets("with none yet, the folder is offered with the kinds", (
      tester,
    ) async {
      folders = [];
      await pump(tester);
      expect(find.text(rs.libraryLocalFolder), findsOneWidget);
      await tester.tap(find.text(rs.libraryLocalFolder));
      await tester.pumpAndSettle();
      await tester.tap(find.text(rs.libraryFolderKindMusic));
      await tester.pumpAndSettle();
      expect(added, 1);
    });

    testWidgets("a folder is removed from its settings, after asking", (
      tester,
    ) async {
      await pump(tester);
      await tester.tap(find.text("Music"));
      await tester.pumpAndSettle();
      expect(find.text("/Volumes/Music"), findsOneWidget);
      expect(find.text(rs.libraryLocalFolderHint), findsOneWidget);

      final remove = find.descendant(
        of: find.byType(RemoveSourceButton),
        matching: find.text(l.libraryRemoveSource),
      );
      await tester.tap(remove);
      await tester.pump();
      expect(
        find.text(rs.libraryRemoveFolderConfirm("Music")),
        findsOneWidget,
      );
      expect(removed, isEmpty);

      // Backing out leaves it.
      await tester.tap(
        find.descendant(
          of: find.byType(RemoveSourceButton),
          matching: find.text(l.cancel),
        ),
      );
      await tester.pump();
      expect(removed, isEmpty);

      await tester.tap(remove);
      await tester.pump();
      await tester.tap(remove);
      await tester.pumpAndSettle();
      expect(removed, ["/Volumes/Music"]);
    });
  });

  test(
    "ignoreArticles and articlesAtEnd are off by default and saved",
    () async {
      final store = MemoryKeyValueStore();
      final loaded = LibraryViewSettings.load(store);
      expect(loaded.ignoreArticles, isFalse);
      expect(loaded.articlesAtEnd, isFalse);
      await const LibraryViewSettings()
          .copyWith(ignoreArticles: true, articlesAtEnd: true)
          .save(store);
      final saved = LibraryViewSettings.load(store);
      expect(saved.ignoreArticles, isTrue);
      expect(saved.articlesAtEnd, isTrue);
    },
  );

  test("videoThumbnails is off by default and saved", () async {
    final store = MemoryKeyValueStore();
    expect(LibraryViewSettings.load(store).videoThumbnails, isFalse);
    await const LibraryViewSettings(videoThumbnails: true).save(store);
    expect(LibraryViewSettings.load(store).videoThumbnails, isTrue);
  });

  test("nameDisplay moves the article only when asked", () {
    final atEnd = nameDisplay(const ["the", "a", "an"], atEnd: true);
    expect(atEnd("The XX"), "XX, The");
    expect(atEnd("Mango"), "Mango");
    expect(nameDisplay(const ["the"], atEnd: false)("The XX"), "The XX");
    expect(nameDisplay(const [], atEnd: true)("The XX"), "The XX");
  });

  test("MusicStats merges artists that differ by capitalization", () {
    final stats = MusicStats.of([
      for (var i = 0; i < 2; i++) TrackTags("/a$i.mp3", artist: "The xx"),
      for (var i = 0; i < 3; i++) TrackTags("/b$i.mp3", artist: "The XX"),
    ], {});
    expect(stats.artists, hasLength(1));
    expect(stats.artists.single.name, "The XX");
    expect(stats.artists.single.tracks, 5);
  });

  testWidgets("NameDisplayScope shows names as the scope says", (tester) async {
    String? shown;
    String? plain;
    await tester.pumpWidget(
      NameDisplayScope(
        display: nameDisplay(const ["the"], atEnd: true),
        child: Builder(
          builder: (context) {
            shown = NameDisplayScope.of(context, "The XX");
            return const SizedBox();
          },
        ),
      ),
    );
    await tester.pumpWidget(
      Builder(
        builder: (context) {
          plain = NameDisplayScope.of(context, "The XX");
          return const SizedBox();
        },
      ),
    );
    expect(shown, "XX, The");
    expect(plain, "The XX");
  });
}

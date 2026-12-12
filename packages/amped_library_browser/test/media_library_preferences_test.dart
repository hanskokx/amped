import "package:amped_l10n/amped_l10n.dart";
import "package:amped_library/amped_library.dart";
import "package:amped_library_browser/amped_library_browser.dart";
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
  localizationsDelegates: AppLocalizations.localizationsDelegates,
  supportedLocales: AppLocalizations.supportedLocales,
  home: Scaffold(body: page),
);

void main() {
  final l = lookupAppLocalizations(const Locale("en"));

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

    /// Opens [dropdown] and picks [choice].
    Future<void> pick(
      WidgetTester tester,
      Finder dropdown,
      String choice,
    ) async {
      await tester.ensureVisible(dropdown);
      await tester.tap(dropdown);
      await tester.pumpAndSettle();
      await tester.tap(find.text(choice).last);
      await tester.pumpAndSettle();
    }

    testWidgets("lists the sorting and filtering of each kind of media", (
      tester,
    ) async {
      await pump(tester);
      for (final heading in [
        l.mediaLibraryPrefsVideos,
        l.mediaLibraryPrefsMusic,
        l.mediaLibraryPrefsPodcasts,
        l.mediaLibraryPrefsAudiobooks,
        l.mediaLibraryPrefsListened,
      ]) {
        expect(find.text(heading), findsOneWidget, reason: heading);
      }
      // The usual: videos by name, all of them, music as the library has it.
      expect(find.text(l.mlVideoSortName), findsOneWidget);
      expect(find.text(l.mlVideoFilterAll), findsOneWidget);
      expect(find.text(l.mediaLibraryPrefsAsLibrary), findsOneWidget);
      expect(find.text(l.mediaLibraryPrefsBookDefault), findsOneWidget);
    });

    testWidgets(
      "picking how videos are sorted and shown changes the settings",
      (
        tester,
      ) async {
        await pump(tester);
        await pick(
          tester,
          find.byType(DropdownButton<VideoSort>),
          l.mlVideoSortAdded,
        );
        expect(settings.videoSort, VideoSort.added);
        await pick(
          tester,
          find.byType(DropdownButton<VideoFilter>),
          l.mlVideoFilterUnwatched,
        );
        expect(settings.videoFilter, VideoFilter.unwatched);
        expect(changes.value, 2);
      },
    );

    testWidgets("the switches hide what was watched or listened to", (
      tester,
    ) async {
      await pump(tester);
      await tester.tap(find.text(l.mlHideWatched));
      await tester.pump();
      expect(settings.hideWatched, isTrue);
      await tester.ensureVisible(find.text(l.mlHideListened));
      await tester.tap(find.text(l.mlHideListened));
      await tester.pump();
      expect(settings.hideListened, isTrue);
      await tester.tap(find.text(l.mlHideListened));
      await tester.pump();
      expect(settings.hideListened, isFalse);
    });

    testWidgets("the music option parses collaborators", (tester) async {
      await pump(tester);
      expect(find.text(l.mediaLibraryPrefsSplitAmpersands), findsNothing);
      await tester.ensureVisible(
        find.text(l.mediaLibraryPrefsParseCollaborators),
      );
      await tester.tap(find.text(l.mediaLibraryPrefsParseCollaborators));
      await tester.pump();
      expect(settings.parseCollaborators, isTrue);
      expect(find.text(l.mediaLibraryPrefsSplitAmpersands), findsOneWidget);
      await tester.ensureVisible(
        find.text(l.mediaLibraryPrefsSplitAmpersands),
      );
      await tester.tap(find.text(l.mediaLibraryPrefsSplitAmpersands));
      await tester.pump();
      expect(settings.splitAmpersands, isTrue);
      await tester.tap(find.text(l.mediaLibraryPrefsParseCollaborators));
      await tester.pump();
      expect(find.text(l.mediaLibraryPrefsSplitAmpersands), findsNothing);
    });

    testWidgets("music is sorted by a column, or as the library has it", (
      tester,
    ) async {
      await pump(tester);
      await pick(
        tester,
        find.byType(DropdownButton<LibraryColumn?>).first,
        l.mlColumnGenre,
      );
      expect(settings.musicSortColumn, LibraryColumn.genre);
      await pick(
        tester,
        find.byType(DropdownButton<LibraryColumn?>).first,
        l.mediaLibraryPrefsAsLibrary,
      );
      expect(settings.musicSortColumn, isNull);
      // The direction is kept apart from the column.
      await tester.tap(find.text(l.mediaLibraryPrefsAscending).first);
      await tester.pump();
      expect(settings.musicSortAscending, isFalse);
    });

    testWidgets("shows what the library was left with", (tester) async {
      settings = const LibraryViewSettings(
        videoSort: VideoSort.watched,
        hideWatched: true,
        musicSortColumn: LibraryColumn.artist,
      );
      await pump(tester);
      expect(find.text(l.mlVideoSortWatched), findsOneWidget);
      expect(find.text(l.mlColumnArtist), findsOneWidget);
      final hide = tester.widget<SwitchListTile>(
        find.widgetWithText(SwitchListTile, l.mlHideWatched),
      );
      expect(hide.value, isTrue);
    });

    testWidgets("takes up a change made elsewhere", (tester) async {
      await pump(tester);
      settings = settings.copyWith(videoSort: VideoSort.aired);
      changes.value++;
      await tester.pump();
      expect(find.text(l.mlVideoSortAired), findsOneWidget);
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
      splitAmpersands: true,
    ).save(store);
    final loaded = LibraryViewSettings.load(store);
    expect(loaded.parseCollaborators, isTrue);
    expect(loaded.splitAmpersands, isTrue);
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
            onAdd: () => added++,
            onRemove: removed.add,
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
      await tester.tap(find.text(l.libraryAddSource));
      await tester.pumpAndSettle();
      expect(find.text(l.libraryLocalFolder), findsOneWidget);
      // Remote kinds follow it.
      expect(find.text("Plex"), findsOneWidget);

      await tester.tap(find.text(l.libraryLocalFolder));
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
      expect(find.text(l.libraryLocalFolder), findsOneWidget);
      await tester.tap(find.text(l.libraryLocalFolder));
      await tester.pump();
      expect(added, 1);
    });

    testWidgets("a folder is removed from its settings, after asking", (
      tester,
    ) async {
      await pump(tester);
      await tester.tap(find.text("Music"));
      await tester.pumpAndSettle();
      expect(find.text("/Volumes/Music"), findsOneWidget);
      expect(find.text(l.libraryLocalFolderHint), findsOneWidget);

      final remove = find.descendant(
        of: find.byType(RemoveSourceButton),
        matching: find.text(l.libraryRemoveSource),
      );
      await tester.tap(remove);
      await tester.pump();
      expect(
        find.text(l.libraryRemoveFolderConfirm("Music")),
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
}

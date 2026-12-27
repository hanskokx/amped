import "package:amped_l10n/amped_l10n.dart";
import "package:amped_library/amped_library.dart";
import "package:amped_media_source/amped_media_source.dart";
import "package:amped_remote_sources/amped_remote_sources.dart";
import "package:amped_remote_sources/src/screens/library_preferences_page.dart";
import "package:amped_remote_sources/src/screens/share_setup_page.dart";
import "package:amped_remote_sources/src/screens/source_form.dart";
import "package:amped_remote_sources/src/widgets/remote_source_card.dart";
import "package:amped_storage/amped_storage.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";

import "support.dart";

void main() {
  final l = lookupAppLocalizations(const Locale("en"));
  final l10n = lookupRemoteSourcesLocalizations(const Locale("en"));

  setUp(newManager);

  Future<void> show(
    WidgetTester tester,
    Widget child, {
    Size size = const Size(900, 1600),
  }) async {
    tester.view
      ..physicalSize = size
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(app(child));
    await tester.pump();
  }

  Future<void> addTwo() async {
    await manager.addNavidrome(
      name: "Home",
      server: "music.local",
      user: "ann",
      password: "pw",
    );
    await manager.addPlex(name: "Plex", server: "plex.local", token: "t");
  }

  testWidgets("with no sources the kinds are listed to pick from", (
    tester,
  ) async {
    await show(tester, RemoteSourcesView(sources: manager));
    expect(find.byType(SourceTypePicker), findsOneWidget);
    await tester.tap(find.text("Jellyfin"));
    await tester.pump();
    expect(find.text(l10n.libraryAddSourceTitle("Jellyfin")), findsOneWidget);
    await tester.tap(find.byTooltip(l10n.libraryBack));
    await tester.pump();
    expect(find.byType(SourceTypePicker), findsOneWidget);
  });

  testWidgets("on a phone the kinds are grouped rows that fit", (tester) async {
    await show(
      tester,
      RemoteSourcesView(sources: manager, handheld: true),
      size: const Size(320, 1400),
    );
    expect(tester.takeException(), isNull);
    for (final title in [
      l10n.libraryMediaServers,
      l10n.libraryNetworkFolders,
      l10n.libraryOnlineSources,
    ]) {
      expect(find.text(title), findsOneWidget);
    }
    for (final type in RemoteSourceType.values) {
      expect(find.byKey(ValueKey(type)), findsOneWidget);
    }
    expect(find.text(l10n.libraryOnThisDevice), findsNothing);
    for (final row in tester.widgetList(find.byType(SourceChoice))) {
      final size = tester.getSize(find.byWidget(row));
      expect(size.height, greaterThanOrEqualTo(60));
      expect(size.width, greaterThan(280));
    }
  });

  for (final (kind, types, folder) in const [
    (
      LibrarySourceKind.videos,
      {
        RemoteSourceType.plex,
        RemoteSourceType.jellyfin,
        RemoteSourceType.smb,
        RemoteSourceType.webdav,
      },
      true,
    ),
    (
      LibrarySourceKind.remote,
      {
        RemoteSourceType.navidrome,
        RemoteSourceType.plex,
        RemoteSourceType.jellyfin,
        RemoteSourceType.smb,
        RemoteSourceType.webdav,
        RemoteSourceType.soundcloud,
      },
      false,
    ),
    (
      LibrarySourceKind.podcasts,
      {
        RemoteSourceType.audiobookshelf,
        RemoteSourceType.smb,
        RemoteSourceType.webdav,
        RemoteSourceType.podcast,
      },
      true,
    ),
    (
      LibrarySourceKind.audiobooks,
      {
        RemoteSourceType.audiobookshelf,
        RemoteSourceType.smb,
        RemoteSourceType.webdav,
      },
      true,
    ),
  ]) {
    testWidgets("adding to ${kind.name} offers only what feeds it, until the "
        "list is back", (tester) async {
      await addTwo();
      await show(
        tester,
        RemoteSourcesView(
          sources: manager,
          startAdding: kind,
          folders: LocalFolders(
            paths: const [],
            onAdd: (_) {},
            onRemove: (_) {},
            kindOf: (_) => FolderKind.mixed,
            onSetKind: (_, _) {},
          ),
        ),
      );
      Set<RemoteSourceType> offered() => {
        for (final type in RemoteSourceType.values)
          if (find.byKey(ValueKey(type)).evaluate().isNotEmpty) type,
      };
      expect(offered(), types);
      expect(
        find.byKey(const ValueKey("local-folder")),
        folder ? findsOneWidget : findsNothing,
      );
      await tester.tap(find.byTooltip(l10n.libraryBack));
      await tester.pump();
      await tester.tap(find.text(l10n.libraryAddSource));
      await tester.pump();
      expect(offered(), RemoteSourceType.values.toSet());
    });
  }

  testWidgets("adding to local asks what the folder holds", (tester) async {
    final added = <FolderKind>[];
    await show(
      tester,
      RemoteSourcesView(
        sources: manager,
        startAdding: LibrarySourceKind.local,
        folders: LocalFolders(
          paths: const [],
          onAdd: added.add,
          onRemove: (_) {},
          kindOf: (_) => FolderKind.mixed,
          onSetKind: (_, _) {},
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey("folder-kind-music")));
    await tester.pumpAndSettle();
    expect(added, [FolderKind.music]);
  });

  testWidgets("sources are listed, edited and added to", (tester) async {
    await addTwo();
    await show(tester, RemoteSourcesView(sources: manager));
    expect(find.byType(RemoteSourceCard), findsNWidgets(2));
    expect(find.text(l10n.libraryRemoteSources), findsOneWidget);
    await tester.tap(find.byTooltip(l.libraryEditSource).first);
    await tester.pump();
    expect(find.text(l10n.libraryEditSourceTitle("Home")), findsOneWidget);
    await tester.tap(find.byTooltip(l10n.libraryBack));
    await tester.pump();

    await tester.tap(find.text(l10n.libraryAddSource));
    await tester.pump();
    expect(find.text(l10n.libraryChooseSourceType), findsOneWidget);
    await tester.tap(find.byTooltip(l10n.libraryBack));
    await tester.pump();
    await tester.tap(find.text(l10n.libraryAddSource));
    await tester.pump();
    await tester.tap(find.text("Plex"));
    await tester.pump();
    expect(find.text(l10n.libraryAddSourceTitle("Plex")), findsOneWidget);
    await tester.tap(find.byTooltip(l10n.libraryBack));
    await tester.pump();
    expect(find.text(l10n.libraryChooseSourceType), findsOneWidget);
  });

  testWidgets("picking a share opens its setup, not the source form", (
    tester,
  ) async {
    await show(tester, RemoteSourcesView(sources: manager));
    for (final title in [l.libraryTypeSamba, "WebDAV"]) {
      await tester.tap(find.text(title));
      await tester.pump();
      expect(find.byType(ShareSetupPage), findsOneWidget);
      expect(find.byType(SourceForm), findsNothing);
      await tester.tap(find.byTooltip(l10n.libraryBack));
      await tester.pump();
      expect(find.byType(SourceTypePicker), findsOneWidget);
    }
  });

  testWidgets("editing a share opens its setup, which can remove it", (
    tester,
  ) async {
    await manager.addShare(
      type: RemoteSourceType.smb,
      name: "Nas",
      url: "smb://nas/Music",
      user: "",
      password: "",
    );
    await show(tester, RemoteSourcesView(sources: manager));
    await tester.tap(find.byTooltip(l.libraryEditSource));
    await tester.pump();
    expect(find.byType(ShareSetupPage), findsOneWidget);
    expect(find.byType(SourceForm), findsNothing);
    expect(find.text(l10n.libraryEditSourceTitle("Nas")), findsOneWidget);
    await tester.tap(find.text(l.libraryRemoveSource));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key("source-remove-confirm")));
    await tester.pumpAndSettle();
    expect(manager.remotes, isEmpty);
    expect(find.byType(ShareSetupPage), findsNothing);
  });

  testWidgets("a handheld page steps back through a share's setup", (
    tester,
  ) async {
    await show(
      tester,
      RemoteSourcesView(sources: manager, handheld: true),
      size: const Size(400, 900),
    );
    await tester.tap(find.text("WebDAV"));
    await tester.pump();
    expect(find.byType(ShareSetupPage), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pump();
    expect(find.byType(ShareSetupPage), findsNothing);
    expect(find.byType(SourceTypePicker), findsOneWidget);
  });

  testWidgets("a single source stands under its heading", (tester) async {
    await manager.addNavidrome(
      name: "Home",
      server: "music.local",
      user: "ann",
      password: "pw",
    );
    await show(tester, RemoteSourcesView(sources: manager));
    expect(find.byType(RemoteSourceCard), findsOneWidget);
  });

  testWidgets("it opens on a source being edited, and onClose is told", (
    tester,
  ) async {
    final config = await manager.addNavidrome(
      name: "Home",
      server: "music.local",
      user: "ann",
      password: "pw",
    );
    var closed = 0;
    await show(
      tester,
      RemoteSourcesView(
        sources: manager,
        startEditing: config,
        onClose: () => closed++,
      ),
    );
    expect(find.text(l10n.libraryEditSourceTitle("Home")), findsOneWidget);
    await tester.tap(find.text(l.cancel));
    expect(closed, 1);
  });

  testWidgets("folders are listed, shown and removed", (tester) async {
    final removed = <String>[];
    var added = 0;
    await show(
      tester,
      RemoteSourcesView(
        sources: manager,
        folders: LocalFolders(
          paths: const ["/music/Rock", r"C:\Music\Jazz", "///"],
          onAdd: (_) => added++,
          onRemove: removed.add,
          kindOf: (_) => FolderKind.mixed,
          onSetKind: (_, _) {},
        ),
      ),
    );
    expect(find.text("Rock"), findsOneWidget);
    expect(find.text("Jazz"), findsOneWidget);
    await tester.tap(find.text(l10n.libraryAddSource));
    await tester.pump();
    await tester.tap(find.text(l10n.libraryLocalFolder));
    await tester.pumpAndSettle();
    expect(find.text(l10n.libraryFolderKindTitle), findsOneWidget);
    expect(added, 0);
    await tester.tap(find.text(l10n.libraryFolderKindAudiobooks));
    await tester.pumpAndSettle();
    expect(added, 1);

    await tester.tap(find.text("Rock"));
    await tester.pump();
    expect(find.text(l10n.libraryLocalFolderHint), findsOneWidget);
    await tester.tap(find.text(l.libraryRemoveSource));
    await tester.pump();
    expect(find.text(l10n.libraryRemoveFolderConfirm("Rock")), findsOneWidget);
    await tester.tap(find.text(l.libraryRemoveSource));
    await tester.pump();
    expect(removed, ["/music/Rock"]);

    await tester.tap(find.text("Jazz"));
    await tester.pump();
    await tester.tap(find.byTooltip(l10n.libraryBack));
    await tester.pump();
    expect(find.text("Jazz"), findsOneWidget);
  });

  testWidgets("a handheld page floats its add button and steps back", (
    tester,
  ) async {
    await addTwo();
    await show(
      tester,
      RemoteSourcesView(
        sources: manager,
        handheld: true,
        localSources: const [Text("On this phone")],
        localChoices: const [Text("A choice of its own")],
      ),
      size: const Size(400, 900),
    );
    expect(find.byType(FloatingActionButton), findsOneWidget);
    expect(find.text("On this phone"), findsOneWidget);
    await tester.tap(find.byType(FloatingActionButton));
    await tester.pump();
    expect(find.text(l10n.libraryChooseSourceType), findsOneWidget);
    expect(find.text("A choice of its own"), findsOneWidget);
    await tester.tap(find.text("Jellyfin"));
    await tester.pump();
    expect(find.text(l10n.libraryAddSourceTitle("Jellyfin")), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pump();
    expect(find.text(l10n.libraryChooseSourceType), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pump();
  });

  testWidgets("the kinds can be picked in a sheet", (tester) async {
    await addTwo();
    final sheets = <bool>[];
    await show(
      tester,
      RemoteSourcesView(
        sources: manager,
        pickInSheet: true,
        onSheet: sheets.add,
      ),
    );
    await tester.tap(find.text(l10n.libraryAddSource));
    await tester.pumpAndSettle();
    expect(find.text(l10n.libraryChooseSourceType), findsOneWidget);
    await tester.tap(find.text("Jellyfin"));
    await tester.pumpAndSettle();
    expect(sheets, [true, false]);
    expect(find.text(l10n.libraryAddSourceTitle("Jellyfin")), findsOneWidget);
  });

  testWidgets("the sheet closes once a source on this device is added", (
    tester,
  ) async {
    await addTwo();
    Widget view(List<Widget> local) => RemoteSourcesView(
      sources: manager,
      pickInSheet: true,
      localSources: local,
    );
    await show(tester, view(const []));
    await tester.tap(find.text(l10n.libraryAddSource));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey("source-kind-sheet")), findsOneWidget);

    await show(tester, view(const [ListTile(title: Text("A new folder"))]));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey("source-kind-sheet")), findsNothing);
    expect(find.text("A new folder"), findsOneWidget);
  });

  testWidgets("it can start on the sheet", (tester) async {
    await show(
      tester,
      RemoteSourcesView(
        sources: manager,
        pickInSheet: true,
        startPicking: true,
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text(l10n.libraryChooseSourceType), findsWidgets);
  });

  testWidgets("it can start on the kinds", (tester) async {
    await addTwo();
    await show(tester, RemoteSourcesView(sources: manager, startPicking: true));
    expect(find.text(l10n.libraryChooseSourceType), findsOneWidget);
    await tester.tap(find.byTooltip(l10n.libraryBack));
    await tester.pump();
    expect(find.byType(RemoteSourceCard), findsNWidgets(2));
  });

  testWidgets("a source that is loading or failed says so", (tester) async {
    final config = RemoteSourceConfig(
      id: "x",
      type: RemoteSourceType.jellyfin,
      name: "Movies",
      server: "http://j",
      user: "ann",
    );
    await show(
      tester,
      Column(
        children: [
          RemoteSourceCard(source: config, onEdit: () {}, loading: true),
          RemoteSourceCard(
            source: config,
            onEdit: () {},
            error: const SourceFailure.text("It broke"),
          ),
        ],
      ),
    );
    expect(find.text(l10n.librarySourceLoading), findsOneWidget);
    expect(find.textContaining("It broke"), findsOneWidget);
  });

  testWidgets("the Preferences page follows the watched folders", (
    tester,
  ) async {
    final folders = WatchFolders(
      library: MediaLibrary(readTags: (files) async => const []),
      store: MemoryKeyValueStore(),
    );
    var added = 0;
    await show(
      tester,
      LibraryPreferencesPage(
        sources: manager,
        watchFolders: folders,
        onAddFolder: (_) => added++,
      ),
    );
    expect(find.text(l.libraryMediaSources), findsWidgets);
    final spec = libraryPreferencesPageSpec(
      sources: manager,
      watchFolders: folders,
      onAddFolder: (_) {},
      startEditing: () => null,
      startAdding: () => null,
      edits: () => 0,
    );
    expect(spec.page, mediaSourcesPreferences);
    expect(spec.title(l), l.libraryMediaSources);
    await tester.pumpWidget(
      app(Builder(builder: (context) => spec.builder(context, active: true))),
    );
    await tester.pump();
    expect(find.byType(LibraryPreferencesPage), findsOneWidget);
    expect(added, 0);
  });
}

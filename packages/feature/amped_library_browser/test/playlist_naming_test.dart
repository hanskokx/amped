import "package:amped_classic_skin/amped_classic_skin.dart";
import "package:amped_l10n/amped_l10n.dart";
import "package:amped_library/amped_library.dart";
import "package:amped_library_browser/amped_library_browser.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";

void main() {
  final l = lookupAppLocalizations(const Locale("en"));
  final l10n = lookupLibraryBrowserLocalizations(const Locale("en"));

  late List<String> created;
  late List<String> renamed;
  late LibraryViewController controller;
  late int mixId;

  Future<void> pump(WidgetTester tester) async {
    created = [];
    renamed = [];
    controller = LibraryViewController();
    final saved = SavedPlaylists();
    addTearDown(saved.dispose);
    await saved.open(MemoryTagCache());
    mixId = (await saved.create("Mix", const [SavedPlaylistItem("/a.mp3")])).id;
    await saved.create("Gym", const []);
    tester.view.physicalSize = const Size(1170, 2400);
    tester.view.devicePixelRatio = 3;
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
            touch: true,
            sourcesOnTop: true,
            controller: controller,
            library: MediaLibrary(),
            playlists: saved,
            colors: const PlEditConfig(),
            localizations: l,
            onPlay: (_) {},
            onEnqueue: (_) {},
            onAddMedia: () {},
            onContextMenu: (_) {},
            onNewPlaylist: () {},
            onCreatePlaylist: (name) async => created.add(name),
            onRenamePlaylist: (id, name) async => renamed.add("$id:$name"),
          ),
        ),
      ),
    );
    await tester.tap(find.byKey(const ValueKey("section:$playlistsSectionId")));
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
  }

  testWidgets("a new playlist is named in the list, and made", (tester) async {
    await pump(tester);
    // The New playlist action opens a name field in the list.
    await tester.tap(find.byKey(const ValueKey("library-page-browse")));
    await tester.pumpAndSettle();
    await tester.tap(find.text(l10n.mlNewPlaylistShort));
    await tester.pump(const Duration(seconds: 1));
    final field = find.byType(EditableText);
    expect(field, findsOneWidget);
    // The name is one that no playlist has.
    expect(
      tester.widget<EditableText>(field).controller.text,
      l.mlPlaylistDefaultName,
    );
    await tester.enterText(field, "Road trip");
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump(const Duration(seconds: 1));
    expect(created, ["Road trip"]);
    expect(find.byType(EditableText), findsNothing);
  });

  testWidgets("naming a playlist can be given up", (tester) async {
    await pump(tester);
    await tester.tap(find.byKey(const ValueKey("library-page-browse")));
    await tester.pumpAndSettle();
    await tester.tap(find.text(l10n.mlNewPlaylistShort));
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(find.byIcon(Icons.close));
    await tester.pump(const Duration(seconds: 1));
    expect(find.byType(EditableText), findsNothing);
    expect(created, isEmpty);
  });

  testWidgets("the controller turns a playlist's row into a field", (
    tester,
  ) async {
    await pump(tester);
    final id = mixId;
    controller.renamePlaylist(id);
    await tester.pump(const Duration(seconds: 1));
    final field = find.byType(EditableText);
    expect(field, findsOneWidget);
    await tester.enterText(field, "Cardio");
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump(const Duration(seconds: 1));
    expect(renamed, hasLength(1));
    expect(renamed.single.endsWith(":Cardio"), isTrue);
    expect(find.byType(EditableText), findsNothing);
  });
}

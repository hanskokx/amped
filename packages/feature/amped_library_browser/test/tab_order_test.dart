import "package:amped_classic_skin/amped_classic_skin.dart";
import "package:amped_l10n/amped_l10n.dart";
import "package:amped_library/amped_library.dart";
import "package:amped_library_browser/amped_library_browser.dart";
import "package:amped_library_browser/src/screens/library_view_touch.dart"
    show inOrder;
import "package:amped_storage/amped_storage.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";

void main() {
  test("tabs follow the order kept, and a new one stays by its neighbor", () {
    expect(inOrder(["a", "b", "c"], const []), ["a", "b", "c"]);
    expect(inOrder(["a", "b", "c"], ["c", "a", "b"]), ["c", "a", "b"]);
    expect(inOrder(["a", "b", "new", "c"], ["c", "a", "b"]), [
      "c",
      "a",
      "b",
      "new",
    ]);
    expect(inOrder(["a", "b"], ["b", "gone", "a"]), ["b", "a"]);
  });

  testWidgets("a long-pressed tab is dragged to another place, which is kept", (
    tester,
  ) async {
    tester.view
      ..physicalSize = const Size(390, 800)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    LibraryViewSettings? saved;

    Widget library(LibraryViewSettings settings) => MaterialApp(
      localizationsDelegates:
          LibraryBrowserLocalizations.localizationsDelegates,
      home: LibraryView(
        settings: settings,
        touch: true,
        sourcesOnTop: true,
        library: MediaLibrary(),
        sections: [
          for (final (id, kind) in [
            ("device", LibrarySourceKind.local),
            ("remote", LibrarySourceKind.remote),
            ("radio", LibrarySourceKind.radio),
          ])
            LibrarySourceSection(
              id: id,
              kind: kind,
              sources: [
                LibrarySource(id: "$id-1", label: id, library: MediaLibrary()),
              ],
            ),
        ],
        colors: const PlEditConfig(),
        localizations: lookupAppLocalizations(const Locale("en")),
        onSettingsChanged: (settings) => saved = settings,
        onPlay: (_) {},
        onEnqueue: (_) {},
        onAddMedia: () {},
        onContextMenu: (_) {},
      ),
    );

    Finder tab(String id) => find.byKey(ValueKey("section:$id"));
    double left(String id) => tester.getTopLeft(tab(id)).dx;

    await tester.pumpWidget(library(const LibraryViewSettings()));
    await tester.pump(const Duration(seconds: 1));
    expect(left("device"), lessThan(left("remote")));

    final drag = await tester.startGesture(tester.getCenter(tab("radio")));
    await tester.pump(const Duration(seconds: 1));
    for (var i = 0; i < 10; i++) {
      await drag.moveBy(const Offset(-30, 0));
      await tester.pump(const Duration(milliseconds: 50));
    }
    await drag.up();
    await tester.pumpAndSettle();

    expect(left("radio"), lessThan(left("device")));
    expect(saved?.tabOrder, ["radio", "device", "remote"]);

    // Read back as it was saved.
    final store = MemoryKeyValueStore();
    await saved!.save(store);
    final read = LibraryViewSettings.load(store);
    expect(read.tabOrder, ["radio", "device", "remote"]);
  });
}

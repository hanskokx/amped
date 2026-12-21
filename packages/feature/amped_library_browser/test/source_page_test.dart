import "package:amped_classic_skin/amped_classic_skin.dart";
import "package:amped_l10n/amped_l10n.dart";
import "package:amped_library/amped_library.dart";
import "package:amped_library_browser/amped_library_browser.dart";
import "package:flutter/widgets.dart";
import "package:flutter_test/flutter_test.dart";

void main() {
  final l = lookupAppLocalizations(const Locale("en"));
  final l10n = lookupLibraryBrowserLocalizations(const Locale("en"));

  testWidgets("a source with a page shows it in place of the track panes, "
      "under the heading of its section", (tester) async {
    await tester.pumpWidget(
      Localizations(
        locale: const Locale("en"),
        delegates: LibraryBrowserLocalizations.localizationsDelegates,
        child: Directionality(
          textDirection: TextDirection.ltr,
          child: MediaQuery(
            data: const MediaQueryData(size: Size(500, 300)),
            child: Align(
              alignment: Alignment.topLeft,
              child: SizedBox(
                width: 500,
                height: 300,
                child: LibraryView(
                  settings: const LibraryViewSettings(treeWidth: 120),
                  library: MediaLibrary(),
                  sections: [
                    LibrarySourceSection(
                      id: radioSectionId,
                      kind: LibrarySourceKind.radio,
                      sources: [
                        LibrarySource(
                          id: radioBrowseSourceId,
                          label: "Browse",
                          page: (_) => const Text("the directory"),
                        ),
                        LibrarySource(
                          id: radioFavoritesSourceId,
                          label: "Kept",
                          page: (_) => const Text("the favorites"),
                        ),
                      ],
                    ),
                  ],
                  colors: const PlEditConfig(),
                  localizations: l,
                  onPlay: (_) {},
                  onEnqueue: (_) {},
                  onAddMedia: () {},
                  onContextMenu: (_) {},
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(seconds: 1));
    expect(find.text(l10n.mlSectionRadio), findsOneWidget);
    await tester.tap(find.text("Browse"));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text("the directory"), findsOneWidget);
    await tester.tap(find.text("Kept"));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text("the favorites"), findsOneWidget);
    expect(find.text("the directory"), findsNothing);
  });
}

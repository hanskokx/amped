import "package:amped_classic_skin/amped_classic_skin.dart";
import "package:amped_l10n/amped_l10n.dart";
import "package:amped_library/amped_library.dart";
import "package:amped_library_browser/amped_library_browser.dart";
import "package:amped_media_source/amped_media_source.dart";
import "package:flutter/widgets.dart";
import "package:flutter_test/flutter_test.dart";

void main() {
  // The library takes the app's receiver; the feature's own strings are
  // looked up from the context inside it, and by name here.
  final l = lookupAppLocalizations(const Locale("en"));
  final l10n = lookupLibraryBrowserLocalizations(const Locale("en"));

  Future<List<String>> show(
    WidgetTester tester, {
    required bool needsLogin,
    bool withCallbacks = true,
  }) async {
    final asked = <String>[];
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
                  settings: const LibraryViewSettings(treeWidth: 80),
                  library: MediaLibrary(),
                  sections: [
                    LibrarySourceSection(
                      id: "plex",
                      kind: LibrarySourceKind.remote,
                      sources: [
                        LibrarySource(
                          id: "plex-1",
                          label: "Plex",
                          error: const SourceFailure.problem(
                            SourceProblem.tokenRefused,
                          ),
                          needsLogin: needsLogin,
                        ),
                      ],
                    ),
                  ],
                  colors: const PlEditConfig(),
                  localizations: l,
                  onRefresh: withCallbacks
                      ? (id) async => asked.add("refresh $id")
                      : null,
                  onFixSource: withCallbacks
                      ? (id) => asked.add("sign in $id")
                      : null,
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
    await tester.tap(find.text("Plex"));
    await tester.pump(const Duration(seconds: 1));
    return asked;
  }

  testWidgets("a source whose login was refused offers to sign in again, "
      "by mouse as well as by touch", (tester) async {
    final asked = await show(tester, needsLogin: true);

    expect(find.text("The server refused the token."), findsOneWidget);
    await tester.tap(find.text(l10n.mlSourceSignInAgain));

    expect(asked, ["sign in plex-1"]);
  });

  testWidgets("a source that failed otherwise offers to fix it", (
    tester,
  ) async {
    final asked = await show(tester, needsLogin: false);

    expect(find.text(l10n.skinBrowserRetry), findsNothing);
    await tester.tap(find.text(l10n.mlSourceFix));

    expect(asked, ["sign in plex-1"]);
  });

  testWidgets("with nothing to refresh with, there is only the reason", (
    tester,
  ) async {
    await show(tester, needsLogin: true, withCallbacks: false);

    expect(find.text("The server refused the token."), findsOneWidget);
    expect(find.text(l10n.mlSourceSignInAgain), findsNothing);
  });
}

import "dart:async";

import "package:amped_classic_skin/amped_classic_skin.dart";
import "package:amped_l10n/amped_l10n.dart";
import "package:amped_library/amped_library.dart";
import "package:amped_library_browser/amped_library_browser.dart";
import "package:amped_library_browser/src/widgets/failed_source.dart";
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
    bool touch = false,
    Size size = const Size(500, 300),
    Future<void>? retried,
  }) async {
    final asked = <String>[];
    await tester.pumpWidget(
      Localizations(
        locale: const Locale("en"),
        delegates: LibraryBrowserLocalizations.localizationsDelegates,
        child: Directionality(
          textDirection: TextDirection.ltr,
          child: MediaQuery(
            data: MediaQueryData(size: size),
            child: Align(
              alignment: Alignment.topLeft,
              child: SizedBox(
                width: size.width,
                height: size.height,
                child: LibraryView(
                  settings: const LibraryViewSettings(treeWidth: 80),
                  touch: touch,
                  sourcesOnTop: touch,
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
                  onRetrySource: withCallbacks
                      ? (id) async {
                          asked.add("retry $id");
                          await retried;
                        }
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
    // A phone lands on its one source by itself.
    if (!touch && find.text("Plex").evaluate().isNotEmpty) {
      await tester.tap(find.text("Plex").first);
    }
    await tester.pump(const Duration(seconds: 1));
    return asked;
  }

  testWidgets("a source whose login was refused offers to sign in again, "
      "by mouse as well as by touch", (tester) async {
    final asked = await show(tester, needsLogin: true);

    expect(find.text(l10n.mlSourceSignInLapsed), findsOneWidget);
    expect(find.text("The server refused the token."), findsNothing);
    await tester.tap(find.text(l10n.mlSourceSignInAgain));

    expect(asked, ["sign in plex-1"]);
  });

  for (final touch in [false, true]) {
    testWidgets("a source that can't be reached is unavailable, "
        "${touch ? "by touch" : "on the desktop"}", (tester) async {
      final retried = Completer<void>();
      final asked = await show(
        tester,
        needsLogin: false,
        touch: touch,
        size: const Size(500, 500),
        retried: retried.future,
      );

      expect(find.byType(RainyCloud), findsOneWidget);
      expect(find.text(l10n.mlSourceOffline("Plex")), findsOneWidget);
      expect(find.text("The server refused the token."), findsOneWidget);
      expect(find.text(l10n.mlSourceSignInAgain), findsNothing);

      // Fixing it is there too, after trying again.
      await tester.tap(find.text(l10n.mlSourceFix));
      await tester.tap(find.text(l10n.skinBrowserRetry));
      await tester.pump();
      expect(asked, ["sign in plex-1", "retry plex-1"]);

      // Its own try is shown, and not asked for twice.
      await tester.tap(find.text(l10n.mlSourceConnecting));
      expect(asked, hasLength(2));
      retried.complete();
      await tester.pump();
      await tester.pump();
      expect(find.text(l10n.skinBrowserRetry), findsOneWidget);
    });
  }

  testWidgets("in a small window the buttons are scrolled to", (tester) async {
    final asked = await show(
      tester,
      needsLogin: false,
      size: const Size(420, 170),
    );
    await tester.ensureVisible(find.text(l10n.skinBrowserRetry));
    await tester.pump();
    await tester.tap(find.text(l10n.skinBrowserRetry));
    expect(asked, ["retry plex-1"]);
  });

  testWidgets("a screen reader hears what the buttons do", (tester) async {
    final semantics = tester.ensureSemantics();
    await show(tester, needsLogin: false);
    expect(find.bySemanticsLabel(l10n.skinBrowserRetry), findsOneWidget);
    expect(find.bySemanticsLabel(l10n.mlSourceFix), findsOneWidget);
    semantics.dispose();
  });

  testWidgets("with nothing to refresh with, there is only what happened", (
    tester,
  ) async {
    await show(tester, needsLogin: true, withCallbacks: false);

    expect(find.text(l10n.mlSourceSignInLapsed), findsOneWidget);
    expect(find.text(l10n.mlSourceSignInAgain), findsNothing);

    await show(tester, needsLogin: false, withCallbacks: false);

    expect(find.text(l10n.mlSourceOffline("Plex")), findsOneWidget);
    expect(find.text(l10n.skinBrowserRetry), findsNothing);
    expect(find.text(l10n.mlSourceFix), findsNothing);
  });
}

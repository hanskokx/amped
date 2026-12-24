import "package:amped_classic_skin/amped_classic_skin.dart";
import "package:amped_l10n/amped_l10n.dart";
import "package:amped_library/amped_library.dart";
import "package:amped_library_browser/amped_library_browser.dart";
import "package:flutter/gestures.dart";
import "package:flutter/widgets.dart";
import "package:flutter_test/flutter_test.dart";
import "package:window_dock/window_dock.dart";

final _delegates = <LocalizationsDelegate<dynamic>>[
  LibraryBrowserLocalizations.delegate,
  ...AppLocalizations.localizationsDelegates,
];

void main() {
  final l = lookupAppLocalizations(const Locale("en"));
  final l10n = lookupLibraryBrowserLocalizations(const Locale("en"));

  Future<
    ({
      List<List<NativeMenuItem>> shown,
      List<String> refreshed,
      List<(String, List<String>)> checked,
      List<List<String>> itemMenus,
    })
  >
  pump(
    WidgetTester tester, {
    bool touch = false,
    bool podcast = true,
    bool Function(String id)? canRefresh,
    bool checks = false,
  }) async {
    final library = MediaLibrary();
    await library.fill(
      (add, _) async => add([
        const TrackTags("a", album: "Show", title: "Alpha", trackNumber: 1),
        const TrackTags("b", album: "Show", title: "Bravo", trackNumber: 2),
      ]),
    );
    final shown = <List<NativeMenuItem>>[];
    final refreshed = <String>[];
    final checked = <(String, List<String>)>[];
    final itemMenus = <List<String>>[];
    await tester.pumpWidget(
      Localizations(
        locale: const Locale("en"),
        delegates: _delegates,
        child: Directionality(
          textDirection: TextDirection.ltr,
          child: MediaQuery(
            data: const MediaQueryData(size: Size(560, 400)),
            child: Align(
              alignment: Alignment.topLeft,
              child: SizedBox(
                width: 560,
                height: 400,
                child: LibraryView(
                  settings: const LibraryViewSettings(treeWidth: 80),
                  library: MediaLibrary(),
                  touch: touch,
                  sections: [
                    LibrarySourceSection(
                      id: "s",
                      kind: podcast
                          ? LibrarySourceKind.podcasts
                          : LibrarySourceKind.remote,
                      sources: [
                        LibrarySource(
                          id: "p",
                          label: "Show",
                          library: library,
                          podcast: podcast,
                        ),
                      ],
                    ),
                  ],
                  colors: const PlEditConfig(),
                  localizations: l,
                  onPlay: (_) {},
                  onEnqueue: (_) {},
                  onAddMedia: () {},
                  onContextMenu: itemMenus.add,
                  onShowChoices: shown.add,
                  onRefresh: (id) async => refreshed.add(id),
                  canRefresh: canRefresh,
                  onCheckEpisodes: checks
                      ? (id, paths) async => checked.add((id, paths))
                      : null,
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text("Show").first);
    await tester.pump(const Duration(seconds: 1));
    return (
      shown: shown,
      refreshed: refreshed,
      checked: checked,
      itemMenus: itemMenus,
    );
  }

  // Below the two rows of episodes, to the right of the sources.
  const empty = Offset(400, 350);

  testWidgets("right-clicking the empty space offers Refresh", (tester) async {
    final r = await pump(tester);
    await tester.tapAt(empty, buttons: kSecondaryButton);
    await tester.pump();
    expect(r.shown, hasLength(1));
    expect(r.shown.single.map((i) => i.label), [l10n.mlMenuRefresh]);
    r.shown.single.single.onSelected?.call();
    expect(r.refreshed, ["p"]);
  });

  testWidgets("right-clicking an episode shows the episode's menu", (
    tester,
  ) async {
    final r = await pump(tester);
    await tester.tap(find.text("Alpha"), buttons: kSecondaryButton);
    await tester.pump();
    expect(r.itemMenus, isNotEmpty);
    expect(r.shown, isEmpty);
  });

  testWidgets("a long press opens it by touch, not by mouse", (tester) async {
    final r = await pump(tester, touch: true);
    await tester.longPressAt(empty);
    await tester.pump();
    expect(r.shown, hasLength(1));
  });

  testWidgets("a mouse long press opens nothing", (tester) async {
    final r = await pump(tester);
    await tester.longPressAt(empty);
    await tester.pump();
    expect(r.shown, isEmpty);
  });

  testWidgets("a view that can't be refreshed has no menu", (tester) async {
    final r = await pump(tester, canRefresh: (_) => false);
    await tester.tapAt(empty, buttons: kSecondaryButton);
    await tester.pump();
    expect(r.shown, isEmpty);
  });

  testWidgets("a podcast view's Refresh checks for new episodes", (
    tester,
  ) async {
    final r = await pump(tester, checks: true);
    await tester.tapAt(empty, buttons: kSecondaryButton);
    await tester.pump();
    r.shown.single.single.onSelected?.call();
    expect(r.checked.map((c) => c.$1), ["p"]);
    expect(r.refreshed, isEmpty);
  });

  testWidgets("another view's Refresh only reads anew", (tester) async {
    final r = await pump(tester, checks: true, podcast: false);
    await tester.tapAt(empty, buttons: kSecondaryButton);
    await tester.pump();
    r.shown.single.single.onSelected?.call();
    expect(r.checked, isEmpty);
    expect(r.refreshed, ["p"]);
  });
}

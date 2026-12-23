import "dart:async";
import "dart:typed_data";
import "dart:ui" as ui;

import "package:amped_classic_skin/amped_classic_skin.dart";
import "package:amped_core/amped_core.dart";
import "package:amped_l10n/amped_l10n.dart";
import "package:amped_library/amped_library.dart";
import "package:amped_library_browser/amped_library_browser.dart";
import "package:amped_library_browser/src/screens/library_view_podcast_search.dart";
import "package:amped_podcast/amped_podcast.dart";
import "package:flutter/widgets.dart";
import "package:flutter_test/flutter_test.dart";

void main() {
  final localizations = lookupAppLocalizations(const Locale("en"));
  final l10n = lookupLibraryBrowserLocalizations(const Locale("en"));
  late ClassicSkinData skin;

  setUpAll(() async {
    final completer = Completer<ui.Image>();
    ui.decodeImageFromPixels(
      Uint8List(280 * 186 * 4),
      280,
      186,
      ui.PixelFormat.rgba8888,
      completer.complete,
    );
    skin = ClassicSkinData(
      name: "test",
      images: {"pledit.bmp": await completer.future},
    );
  });

  late List<String> searched;
  late List<String> subscribed;
  late int added;
  late List<String> read;
  late Result<Podcast, AppError> details;
  late Result<List<PodcastSearchResult>, AppError> answer;

  setUp(() {
    searched = [];
    subscribed = [];
    added = 0;
    read = [];
    details = const Result.ok(
      Podcast(
        title: "Quiet Hours",
        description: "Slow talk at night.",
        episodes: [PodcastEpisode(id: "1", title: "Dusk", audioUrl: "u")],
      ),
    );
    answer = const Result.ok([
      PodcastSearchResult(
        name: "Quiet Hours",
        feed: "http://quiet/feed",
        author: "Ada",
        genre: "Society",
        episodes: 12,
      ),
      PodcastSearchResult(name: "Quiet Minds", feed: "http://minds/feed"),
    ]);
  });

  Future<MediaLibrary> pumpView(
    WidgetTester tester, {
    bool discovery = true,
    bool touch = false,
    bool podcastSource = false,
  }) async {
    final library = MediaLibrary(readTags: (files) async => const []);
    await library.fill(
      (add, _) async => add([const TrackTags("/a.mp3", title: "Alpha")]),
    );
    await tester.pumpWidget(
      Localizations(
        locale: const Locale("en"),
        delegates: LibraryBrowserLocalizations.localizationsDelegates,
        child: Directionality(
          textDirection: TextDirection.ltr,
          child: MediaQuery(
            data: const MediaQueryData(size: Size(900, 300)),
            child: Align(
              alignment: Alignment.topLeft,
              child: SizedBox(
                width: 900,
                height: 450,
                child: LibraryView(
                  library: library,
                  // Without a podcast source the view makes the local music
                  // library its own, which has no podcasts to add.
                  sections: podcastSource
                      ? [
                          LibrarySourceSection(
                            id: "podcasts",
                            kind: LibrarySourceKind.podcasts,
                            sources: [
                              LibrarySource(
                                id: "p",
                                label: "Show",
                                library: library,
                                podcast: true,
                              ),
                            ],
                          ),
                        ]
                      : null,
                  settings: LibraryViewSettings(
                    musicLayout: MusicLayout.browser,
                    treeWidth: 80,
                    sourceId: podcastSource ? "p" : localSourceId,
                  ),
                  skin: skin,
                  colors: skin.pledit,
                  localizations: localizations,
                  touch: touch,
                  onPlay: (_) {},
                  onEnqueue: (_) {},
                  onAddMedia: () {},
                  onContextMenu: (_) {},
                  podcasts: discovery
                      ? PodcastDiscovery(
                          search: (term) async {
                            searched.add(term);
                            return answer;
                          },
                          onSubscribe: (podcast) =>
                              subscribed.add(podcast.feed),
                          onAdd: () => added++,
                          details: (podcast) async {
                            read.add(podcast.feed);
                            return details;
                          },
                        )
                      : null,
                ),
              ),
            ),
          ),
        ),
      ),
    );
    return library;
  }

  Future<void> type(WidgetTester tester, String text) async {
    await tester.tap(find.byType(EditableText));
    await tester.pump();
    await tester.enterText(find.byType(EditableText), text);
    await tester.pump();
  }

  Future<void> rest(WidgetTester tester) async {
    await tester.pump(PodcastSearchResults.delay);
    await tester.pump();
  }

  const addButton = ValueKey("add-podcast-button");

  testWidgets("the plus button beside the search field opens the dialog", (
    tester,
  ) async {
    await pumpView(tester, podcastSource: true);
    await tester.tap(find.byKey(addButton));
    expect(added, 1);
  });

  testWidgets("there is no plus button where podcasts can't be added", (
    tester,
  ) async {
    await pumpView(tester, discovery: false, podcastSource: true);
    expect(find.byKey(addButton), findsNothing);
  });

  testWidgets("the plus button is only where podcasts are browsed", (
    tester,
  ) async {
    // The local library is music: the discovery the app hands the view is
    // for the podcast sections alone.
    await pumpView(tester);
    expect(find.byKey(addButton), findsNothing);
    await type(tester, "quiet");
    await rest(tester);
    expect(searched, isEmpty);
    expect(find.text(l10n.mlPodcastSearchHeading), findsNothing);
  });

  testWidgets("a search the library answers does not look for podcasts", (
    tester,
  ) async {
    await pumpView(tester, podcastSource: true);
    await type(tester, "alp");
    await rest(tester);
    expect(searched, isEmpty);
    expect(find.text(l10n.mlPodcastSearchHeading), findsNothing);
  });

  testWidgets("a search with no local result lists the podcasts that match", (
    tester,
  ) async {
    await pumpView(tester, podcastSource: true);
    await type(tester, "quiet");
    expect(find.text(l10n.mlPodcastSearching), findsOneWidget);
    await rest(tester);
    expect(searched, ["quiet"]);
    expect(find.text(l10n.mlPodcastSearchHeading), findsOneWidget);
    expect(find.text("Quiet Hours"), findsOneWidget);
    expect(find.text("Quiet Minds"), findsOneWidget);

    await tester.tap(
      find.byKey(const ValueKey("podcast-subscribe:http://minds/feed")),
    );
    expect(subscribed, ["http://minds/feed"]);
  });

  testWidgets("a result says who made the show and how much there is", (
    tester,
  ) async {
    await pumpView(tester, podcastSource: true);
    await type(tester, "quiet");
    await rest(tester);
    expect(find.text("Ada · Society · 12 episodes"), findsOneWidget);
    expect(read, isEmpty);
  });

  testWidgets("the info button reads the feed, with no second Subscribe", (
    tester,
  ) async {
    await pumpView(tester, podcastSource: true);
    await type(tester, "quiet");
    await rest(tester);
    await tester.tap(
      find.byKey(const ValueKey("podcast-about:http://quiet/feed")),
    );
    await tester.pump();
    await tester.pump();
    expect(read, ["http://quiet/feed"]);
    expect(find.text("Slow talk at night."), findsOneWidget);
    expect(find.text("Dusk"), findsOneWidget);
    expect(find.text(l10n.mlPodcastSubscribe), findsNWidgets(2));
  });

  testWidgets("a feed that can't be read says so", (tester) async {
    details = const Result.error(NetworkError("offline"));
    await pumpView(tester, podcastSource: true);
    await type(tester, "quiet");
    await rest(tester);
    await tester.tap(find.text("Quiet Hours"));
    await tester.pump();
    await tester.pump();
    expect(find.text(l10n.mlPodcastDetailsFailed), findsOneWidget);
  });

  testWidgets("a term that is too short is not searched for", (tester) async {
    await pumpView(tester, podcastSource: true);
    await type(tester, "q");
    await rest(tester);
    expect(searched, isEmpty);
    expect(find.text(l10n.mlPodcastSearching), findsNothing);
  });

  testWidgets("typing on searches for the last term only", (tester) async {
    await pumpView(tester, podcastSource: true);
    await type(tester, "qui");
    await tester.pump(PodcastSearchResults.delay ~/ 2);
    await tester.enterText(find.byType(EditableText), "quiet");
    await rest(tester);
    expect(searched, ["quiet"]);
  });

  testWidgets("a search that finds nothing, or fails, says so", (tester) async {
    answer = const Result.ok([]);
    await pumpView(tester, podcastSource: true);
    await type(tester, "zzz");
    await rest(tester);
    expect(find.text(l10n.mlPodcastSearchNone), findsOneWidget);

    answer = const Result.error(NetworkError("offline"));
    await tester.enterText(find.byType(EditableText), "zzzz");
    await rest(tester);
    expect(find.text(l10n.mlPodcastSearchFailed), findsOneWidget);
  });

  testWidgets("by touch the plus button and the results are there too", (
    tester,
  ) async {
    await pumpView(tester, touch: true, podcastSource: true);
    expect(find.byKey(addButton), findsOneWidget);
    await type(tester, "quiet");
    await rest(tester);
    expect(find.text("Quiet Hours"), findsOneWidget);
  });
}

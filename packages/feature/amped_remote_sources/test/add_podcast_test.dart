import "package:amped_core/amped_core.dart";
import "package:amped_l10n/amped_l10n.dart";
import "package:amped_library/amped_library.dart";
import "package:amped_podcast/amped_podcast.dart";
import "package:amped_remote_sources/amped_remote_sources.dart";
import "package:amped_remote_sources/src/api/remote_sources_api.dart";
import "package:amped_remote_sources/src/bloc/add_podcast_bloc.dart";
import "package:amped_storage/amped_storage.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";

/// What the dialog asks of the sources, answered from lists.
class _Api implements RemoteSourcesApi {
  final List<SourceSave> saved = [];
  final List<String> searches = [];
  final List<RemoteSourceConfig> subscribers = [];
  List<PodcastSearchResult> results = const [
    PodcastSearchResult(name: "Quiet Hours", feed: "http://quiet/feed"),
    PodcastSearchResult(name: "Loud Minds", feed: "http://loud/feed"),
  ];
  AppError? searchFailure;
  AppError? saveFailure;

  @override
  Future<Result<List<PodcastSearchResult>, AppError>> searchPodcasts(
    String term,
  ) async {
    searches.add(term);
    return searchFailure == null
        ? Result.ok(results)
        : Result.error(searchFailure!);
  }

  @override
  Future<Result<void, AppError>> save(SourceSave request) async {
    saved.add(request);
    return saveFailure == null
        ? const Result.ok(null)
        : Result.error(saveFailure!);
  }

  @override
  Future<Result<List<RemoteSourceConfig>, AppError>>
  podcastSubscribers() async => Result.ok(subscribers);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  final l10n = lookupRemoteSourcesLocalizations(const Locale("en"));
  final text = lookupAppLocalizations(const Locale("en"));
  late _Api api;

  setUp(() => api = _Api());

  group("the bloc", () {
    late AddPodcastBloc bloc;

    setUp(() => bloc = AddPodcastBloc(api));
    tearDown(() => bloc.close());

    test("searches for the term, trimmed", () async {
      bloc.add(const AddPodcastSearched("  quiet "));
      final state = await bloc.stream.firstWhere((s) => s.results != null);
      expect(api.searches, ["quiet"]);
      expect(state.results, hasLength(2));
      expect(state.searching, isFalse);
    });

    test("an empty term searches for nothing", () async {
      bloc.add(const AddPodcastSearched("   "));
      await Future<void>.delayed(Duration.zero);
      expect(api.searches, isEmpty);
      expect(bloc.state.searching, isFalse);
    });

    test("a failed search says why", () async {
      api.searchFailure = const NetworkError("offline");
      bloc.add(const AddPodcastSearched("quiet"));
      final state = await bloc.stream.firstWhere((s) => s.error != null);
      expect(state.results, isNull);
      expect(state.searching, isFalse);
    });

    test("a subscription is saved and remembered by its feed", () async {
      const request = AddPodcast(
        name: "Quiet Hours",
        feed: "http://quiet/feed",
        settings: SourceSettings(),
      );
      bloc.add(const AddPodcastSubscribed("http://quiet/feed", request));
      final state = await bloc.stream.firstWhere(
        (s) => s.subscribed.isNotEmpty,
      );
      expect(state.subscribed, ["http://quiet/feed"]);
      expect(state.subscribing, isNull);
      expect(api.saved, [request]);
    });

    test("a subscription that fails is not remembered", () async {
      api.saveFailure = const NetworkError("offline");
      const request = AddPodcast(
        name: "Quiet Hours",
        feed: "http://quiet/feed",
        settings: SourceSettings(),
      );
      bloc.add(const AddPodcastSubscribed("http://quiet/feed", request));
      final state = await bloc.stream.firstWhere((s) => s.error != null);
      expect(state.subscribed, isEmpty);
      expect(state.subscribing, isNull);
    });
  });

  group("the dialog", () {
    late LibrarySourceManager sources;
    late int closed;

    setUp(() {
      closed = 0;
      sources = LibrarySourceManager(
        store: MemoryKeyValueStore(),
        local: MediaLibrary(readTags: (files) async => const []),
        credentials: _Credentials(),
      );
    });

    tearDown(() => sources.dispose());

    Future<void> open(
      WidgetTester tester, {
      PodcastSearchResult? initial,
    }) async {
      tester.view
        ..physicalSize = const Size(700, 900)
        ..devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: AddPodcastFlow(
              sources: sources,
              api: api,
              initial: initial,
              onClose: () => closed++,
            ),
          ),
        ),
      );
      await tester.pump();
    }

    Future<void> search(WidgetTester tester) async {
      await tester.enterText(
        find.byKey(const ValueKey("add-podcast-term")),
        "quiet",
      );
      await tester.tap(find.byKey(const ValueKey("add-podcast-search")));
      await tester.pump();
      await tester.pump();
    }

    testWidgets("lists what a search finds, with a button each", (
      tester,
    ) async {
      await open(tester);
      await search(tester);
      expect(api.searches, ["quiet"]);
      expect(find.text("Quiet Hours"), findsOneWidget);
      expect(find.text("Loud Minds"), findsOneWidget);
      expect(find.text(l10n.addPodcastSubscribe), findsNWidgets(2));
    });

    testWidgets("says when nothing was found", (
      tester,
    ) async {
      api.results = const [];
      await open(tester);
      await search(tester);
      expect(find.text(l10n.libraryPodcastNoResults), findsOneWidget);
    });

    testWidgets("before the first search, invites one", (tester) async {
      await open(tester);
      expect(find.text(l10n.addPodcastEmptyPrompt), findsOneWidget);
      await search(tester);
      expect(find.text(l10n.addPodcastEmptyPrompt), findsNothing);
    });

    testWidgets("subscribes to the one picked, to this device", (tester) async {
      await open(tester);
      await search(tester);
      await tester.tap(find.text(l10n.addPodcastSubscribe).first);
      await tester.pump();
      await tester.pump();
      final request = api.saved.single as AddPodcast;
      expect(request.name, "Quiet Hours");
      expect(request.feed, "http://quiet/feed");
      expect(find.text(l10n.addPodcastSubscribed), findsOneWidget);
      expect(find.text(l10n.addPodcastSubscribe), findsOneWidget);
      // The dialog stays open for the next one.
      expect(closed, 0);
    });

    testWidgets("asks where it goes when a server can subscribe", (
      tester,
    ) async {
      api.subscribers.add(
        RemoteSourceConfig(
          id: "abs-1",
          type: RemoteSourceType.audiobookshelf,
          name: "Shelf",
          server: "http://shelf",
          user: "me",
        ),
      );
      await open(tester);
      await search(tester);
      await tester.tap(find.text(l10n.addPodcastSubscribe).first);
      await tester.pumpAndSettle();
      expect(find.text(l10n.libraryPodcastWhereTitle), findsOneWidget);
      await tester.tap(find.text("Shelf"));
      await tester.pumpAndSettle();
      final request = api.saved.single as SubscribePodcast;
      expect(request.sourceId, "abs-1");
      expect(request.feed, "http://quiet/feed");
    });

    testWidgets("calling off the choice subscribes to nothing", (tester) async {
      api.subscribers.add(
        RemoteSourceConfig(
          id: "abs-1",
          type: RemoteSourceType.audiobookshelf,
          name: "Shelf",
          server: "http://shelf",
          user: "me",
        ),
      );
      await open(tester);
      await search(tester);
      await tester.tap(find.text(l10n.addPodcastSubscribe).first);
      await tester.pumpAndSettle();
      await tester.tap(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.text(text.cancel),
        ),
      );
      await tester.pumpAndSettle();
      expect(api.saved, isEmpty);
      expect(closed, 0);
    });

    testWidgets("a podcast the library found is subscribed to at once", (
      tester,
    ) async {
      await open(
        tester,
        initial: const PodcastSearchResult(
          name: "Quiet Hours",
          feed: "http://quiet/feed",
        ),
      );
      await tester.pump();
      await tester.pump();
      expect(api.saved.single, isA<AddPodcast>());
      // Done, the dialog closes by itself.
      expect(closed, 1);
    });

    testWidgets("Close leaves the dialog", (tester) async {
      await open(tester);
      await tester.tap(find.byKey(const ValueKey("add-podcast-close")));
      expect(closed, 1);
    });
  });
}

class _Credentials implements RemoteCredentialStore {
  @override
  Future<RemoteLogin?> read(String server) async => null;

  @override
  Future<void> write(String server, RemoteLogin login) async {}

  @override
  Future<void> delete(String server) async {}
}

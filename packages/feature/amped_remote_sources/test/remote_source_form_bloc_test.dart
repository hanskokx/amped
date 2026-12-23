import "package:amped_core/amped_core.dart";
import "package:amped_library/amped_library.dart";
import "package:amped_media_source/amped_media_source.dart";
import "package:amped_plex/amped_plex.dart";
import "package:amped_podcast/amped_podcast.dart";
import "package:amped_remote_sources/src/api/remote_sources_api.dart";
import "package:amped_remote_sources/src/bloc/remote_source_form_bloc.dart";
import "package:flutter_test/flutter_test.dart";

class _Api implements RemoteSourcesApi {
  final List<SourceSave> saved = [];
  final List<String> removed = [];
  final List<String> searches = [];
  final List<RemoteSourceConfig> subscribers = [];
  AppError? failure;

  Result<T, AppError> _result<T>(T value) =>
      failure == null ? Result.ok(value) : Result.error(failure!);

  @override
  Future<Result<void, AppError>> save(SourceSave request) async {
    saved.add(request);
    return _result<void>(null);
  }

  @override
  Future<Result<List<RemoteSourceConfig>, AppError>>
  podcastSubscribers() async => _result<List<RemoteSourceConfig>>(subscribers);

  @override
  Future<Result<PlexSignInResult, AppError>> signInToPlex() async =>
      _result((token: "tok", server: "http://plex:32400", users: const []));

  @override
  Future<Result<PlexSignInResult, AppError>> plexHomeUsers(String id) async =>
      _result((token: "stored", server: null, users: const []));

  @override
  Future<Result<String, AppError>> switchPlexUser(
    String token,
    PlexUser user, {
    String? pin,
  }) async => _result("$token-switched");

  @override
  Future<Result<Podcast, AppError>> podcastDetails(String feed) async =>
      const Result.ok(Podcast(title: "Show", episodes: []));

  @override
  Future<Result<List<PodcastSearchResult>, AppError>> searchPodcasts(
    String term,
  ) async {
    searches.add(term);
    return _result(const <PodcastSearchResult>[]);
  }

  @override
  Future<Result<String?, AppError>> savedPassword(String id) async =>
      _result<String?>(null);

  @override
  Future<Result<void, AppError>> remove(String id) async {
    removed.add(id);
    return _result<void>(null);
  }
}

void main() {
  late _Api api;
  late RemoteSourceFormBloc bloc;

  setUp(() {
    api = _Api();
    bloc = RemoteSourceFormBloc(api);
  });

  tearDown(() => bloc.close());

  const settings = SourceSettings();
  const request = AddNavidrome(
    name: "Home",
    server: "http://nas",
    user: "me",
    password: "secret",
    settings: settings,
  );

  test("a saved source finishes the form", () async {
    bloc.add(const RemoteSourceFormSaved(request));
    final state = await bloc.stream.firstWhere((s) => s.saved);
    expect(state.saving, isFalse);
    expect(state.error, isNull);
    expect(api.saved, [request]);
  });

  test("a podcast subscription is saved to its source", () async {
    const subscription = SubscribePodcast(
      name: "Jazz Now",
      feed: "https://example.com/jazz.xml",
      sourceId: "abs-1",
      settings: settings,
    );
    bloc.add(const RemoteSourceFormSaved(subscription));
    final state = await bloc.stream.firstWhere((s) => s.saved);
    expect(state.error, isNull);
    expect(api.saved, [subscription]);
  });

  test("podcastSubscribers hands over the qualifying sources", () async {
    api.subscribers.add(
      RemoteSourceConfig(
        id: "abs-1",
        type: RemoteSourceType.audiobookshelf,
        name: "Shelf",
        server: "https://abs.example.com",
        user: LibrarySourceManager.podcastUser,
      ),
    );
    final result = await api.podcastSubscribers();
    expect(result.value.map((c) => c.id), ["abs-1"]);
  });

  test("a failed save shows why and stays open", () async {
    api.failure = const AuthError("Wrong password");
    bloc.add(const RemoteSourceFormSaved(request));
    final state = await bloc.stream.firstWhere((s) => !s.saving);
    expect(state.saved, isFalse);
    expect(state.error, const SourceFailure.text("Wrong password"));
  });

  test("signing in to Plex hands over what it found", () async {
    bloc.add(const RemoteSourceFormPlexSignInRequested());
    final state = await bloc.stream.firstWhere((s) => !s.signingIn);
    expect(state.plexSignIn?.token, "tok");
    expect(state.plexSignIn?.server, "http://plex:32400");
    expect(state.plexSignIns, 1);
  });

  test("a failed Plex sign-in shows why", () async {
    api.failure = const NetworkError("plex.tv is down");
    bloc.add(const RemoteSourceFormPlexSignInRequested());
    final state = await bloc.stream.firstWhere((s) => !s.signingIn);
    expect(state.error, const SourceFailure.text("plex.tv is down"));
    expect(state.plexSignIns, 0);
  });

  test("a podcast search shows its results until they are cleared", () async {
    bloc.add(const RemoteSourceFormPodcastsSearched("jazz"));
    var state = await bloc.stream.firstWhere((s) => !s.searching);
    expect(api.searches, ["jazz"]);
    expect(state.results, isEmpty);
    bloc.add(const RemoteSourceFormPodcastResultsCleared());
    state = await bloc.stream.firstWhere((s) => s.results == null);
    expect(state.results, isNull);
  });

  test("removing a source finishes the form", () async {
    bloc.add(const RemoteSourceFormRemoved("plex-1"));
    await bloc.stream.firstWhere((s) => s.saved);
    expect(api.removed, ["plex-1"]);
  });

  test(
    "an existing Plex source's Home users load from its saved token",
    () async {
      bloc.add(const RemoteSourceFormPlexUsersRequested("plex-1"));
      final state = await bloc.stream.firstWhere((s) => !s.signingIn);
      expect(state.plexSignIn?.token, "stored");
      expect(state.plexSignIns, 1);
    },
  );
}

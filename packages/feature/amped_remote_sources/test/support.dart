import "package:amped_l10n/amped_l10n.dart";
import "package:amped_library/amped_library.dart";
import "package:amped_media_source/amped_media_source.dart";
import "package:amped_plex/amped_plex.dart";
import "package:amped_podcast/amped_podcast.dart";
import "package:amped_remote_sources/amped_remote_sources.dart";
import "package:amped_remote_sources/src/api/remote_sources_api.dart";
import "package:amped_remote_sources/src/screens/source_form.dart";
import "package:amped_storage/amped_storage.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";

class _Remote extends RemoteLibrarySource {
  _Remote(this.failure);

  final Exception? failure;

  @override
  Future<void> check() async {
    if (failure != null) throw failure!;
  }

  @override
  Future<void> load(
    void Function(List<TrackTags> tracks) add,
    bool Function() isCancelled,
  ) async {}

  @override
  String streamUrl(String id) => "http://x/$id";

  @override
  void close() {}
}

/// A remote whose server can subscribe to podcasts, as Audiobookshelf's
/// does: what it was told to subscribe is recorded, not done.
class _PodcastSubscriber extends _Remote implements SubscribesToPodcasts {
  _PodcastSubscriber(super.failure);

  @override
  Future<void> subscribePodcast(String title, String feedUrl) async =>
      subscriptions.add((title: title, feed: feedUrl));
}

class _Pkce extends PkceSignIn {
  _Pkce()
    : super(
        authorizeUrl: Uri.parse("http://x/authorize"),
        tokenUrl: Uri.parse("http://x/token"),
        clientId: "id",
        clientSecret: "secret",
      );

  @override
  Future<OAuthTokens> signIn(BrowserOpener open) async {
    if (pkceFails) throw const BrowserSignInException("Closed the browser");
    return OAuthTokens(
      accessToken: "access",
      refreshToken: "refresh",
      expires: DateTime(2100),
    );
  }
}

class _Credentials implements RemoteCredentialStore {
  final Map<String, RemoteLogin> logins = {};

  @override
  Future<RemoteLogin?> read(String server) async => logins[server];

  @override
  Future<void> write(String server, RemoteLogin login) async =>
      logins[server] = login;

  @override
  Future<void> delete(String server) async => logins.remove(server);
}

class _PlexSignIn extends PlexSignIn {
  _PlexSignIn(this.users);

  final List<PlexUser> users;
  String? switchedPin;

  @override
  Future<String> signIn(
    BrowserOpener opener, {
    Duration interval = const Duration(seconds: 2),
    Duration timeout = const Duration(minutes: 5),
  }) async => "plex-token";

  @override
  Future<List<String>> servers(String token) async => ["http://plex:32400"];

  @override
  Future<List<PlexUser>> homeUsers(String token) async => users;

  @override
  Future<String> switchUser(
    String token,
    PlexUser user, {
    String? pin,
  }) async {
    switchedPin = pin;
    return "token-of-${user.name}";
  }

  @override
  void close() {}
}

late _Credentials credentials;
late LibrarySourceManager manager;
Exception? checkFailure;
List<PlexUser> plexUsers = const [];
late _PlexSignIn plexSignIn;
String? searchBase;
bool pkceFails = true;
int done = 0;

/// What the fake remotes were told to subscribe to, in order.
List<({String title, String feed})> subscriptions = [];

LibrarySourceManager newManager() {
  credentials = _Credentials();
  checkFailure = null;
  searchBase = null;
  pkceFails = true;
  subscriptions = [];
  plexUsers = const [
    PlexUser(uuid: "1", name: "Owner"),
    PlexUser(uuid: "2", name: "Kid", protected: true),
  ];
  plexSignIn = _PlexSignIn(plexUsers);
  return manager = LibrarySourceManager(
    store: MemoryKeyValueStore(),
    local: MediaLibrary(readTags: (files) async => const []),
    credentials: credentials,
    remoteFactory: (config, password) =>
        config.type == RemoteSourceType.audiobookshelf
        ? _PodcastSubscriber(checkFailure)
        : _Remote(checkFailure),
    plexSignIn: () => plexSignIn,
    browserOpener: (url) async {},
    pkceFor: (id, secret) => _Pkce(),
  );
}

Widget app(Widget child) => MaterialApp(
  localizationsDelegates: const [
    ...AppLocalizations.localizationsDelegates,
    RemoteSourcesLocalizations.delegate,
  ],
  supportedLocales: AppLocalizations.supportedLocales,
  home: Scaffold(body: child),
);

Future<void> showForm(
  WidgetTester tester,
  RemoteSourceType type, {
  RemoteSourceConfig? editing,
  bool showBack = true,
}) async {
  tester.view
    ..physicalSize = const Size(900, 1800)
    ..devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  done = 0;
  await tester.pumpWidget(
    app(
      SourceForm(
        key: UniqueKey(),
        api: searchBase == null
            ? null
            : RemoteSourcesApi(
                manager,
                search: () => ItunesSearch(base: searchBase!),
              ),
        sources: manager,
        type: type,
        editing: editing,
        showBack: showBack,
        onDone: () => done++,
      ),
    ),
  );
  await tester.pump();
}

Future<void> type(WidgetTester tester, int field, String text) async {
  await tester.enterText(find.byType(TextField).at(field), text);
  await tester.pump();
}

/// Presses a button, and waits out the saving that follows.
Future<void> press(WidgetTester tester, String label) async {
  await tester.tap(find.text(label));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 50));
  await tester.pump(const Duration(milliseconds: 50));
}

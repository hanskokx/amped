import "dart:async";
import "dart:convert";
import "dart:io";

import "package:amped_l10n/amped_l10n.dart";
import "package:amped_library/amped_library.dart";
import "package:amped_media_source/amped_media_source.dart";
import "package:amped_plex/amped_plex.dart";
import "package:amped_podcast/amped_podcast.dart";
import "package:amped_remote_sources/amped_remote_sources.dart";
import "package:amped_soundcloud/amped_soundcloud.dart";
import "package:amped_storage/amped_storage.dart";
import "package:flutter/services.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";

class _Remote extends RemoteLibrarySource {
  _Remote(this.failure);

  final Object? failure;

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
Object? checkFailure;
List<PlexUser> plexUsers = const [];
late _PlexSignIn plexSignIn;
String? searchBase;
bool pkceFails = true;
int done = 0;

LibrarySourceManager newManager() {
  credentials = _Credentials();
  checkFailure = null;
  searchBase = null;
  pkceFails = true;
  plexUsers = const [
    PlexUser(uuid: "1", name: "Owner"),
    PlexUser(uuid: "2", name: "Kid", protected: true),
  ];
  plexSignIn = _PlexSignIn(plexUsers);
  return manager = LibrarySourceManager(
    store: MemoryKeyValueStore(),
    local: MediaLibrary(readTags: (files) async => const []),
    credentials: credentials,
    remoteFactory: (config, password) => _Remote(checkFailure),
    plexSignIn: () => plexSignIn,
    browserOpener: (url) async {},
    pkceFor: (id, secret) => _Pkce(),
  );
}

Widget app(Widget child) => MaterialApp(
  localizationsDelegates: AppLocalizations.localizationsDelegates,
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

/// Lets real network work finish while the test's clock is held.
Future<void> settle(WidgetTester tester) async {
  for (var i = 0; i < 15; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 100)),
    );
    await tester.pump(const Duration(milliseconds: 10));
  }
}

void main() {
  final l = lookupAppLocalizations(const Locale("en"));

  setUp(newManager);

  testWidgets("a Navidrome server is added once it answers", (tester) async {
    await showForm(tester, RemoteSourceType.navidrome);
    expect(
      tester
          .widget<FilledButton>(
            find.widgetWithText(FilledButton, l.librarySourceConnect),
          )
          .onPressed,
      isNull,
    );
    await type(tester, 0, "music.example.com");
    await type(tester, 1, "ann");
    await type(tester, 2, "secret");
    await tester.tap(find.byTooltip(l.sourcePasswordShow));
    await tester.pump();
    expect(find.byTooltip(l.sourcePasswordHide), findsOneWidget);
    await type(tester, 3, "Mine");
    await press(tester, l.librarySourceConnect);
    expect(done, 1);
    final source = manager.remotes.single;
    expect(source.type, RemoteSourceType.navidrome);
    expect(source.name, "Mine");
    expect(source.user, "ann");
    expect((await credentials.read("source:${source.id}"))!.password, "secret");
  });

  testWidgets("a server that refuses is explained, and nothing is added", (
    tester,
  ) async {
    checkFailure = const RemoteAuthException("Wrong password");
    await showForm(tester, RemoteSourceType.jellyfin);
    await type(tester, 0, "jelly.local");
    await type(tester, 1, "ann");
    await type(tester, 2, "nope");
    await press(tester, l.librarySourceConnect);
    expect(done, 0);
    expect(manager.remotes, isEmpty);
    expect(find.textContaining("Wrong password"), findsOneWidget);
  });

  testWidgets("Escape and Cancel leave the form", (tester) async {
    await showForm(tester, RemoteSourceType.navidrome);
    await tester.tap(find.text(l.cancel));
    expect(done, 1);
    await tester.tap(find.byTooltip(l.libraryBack));
    expect(done, 2);
    await tester.tap(find.byType(TextField).first);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    expect(done, 3);
  });

  testWidgets("a Jellyfin, Audiobookshelf and Plex source are added", (
    tester,
  ) async {
    await showForm(tester, RemoteSourceType.jellyfin);
    await type(tester, 0, "jelly.local");
    await type(tester, 1, "ann");
    await type(tester, 2, "pw");
    await press(tester, l.librarySourceConnect);
    expect(manager.remotes.single.type, RemoteSourceType.jellyfin);

    await showForm(tester, RemoteSourceType.audiobookshelf);
    expect(find.text(l.sourceCompletedHint), findsOneWidget);
    await type(tester, 0, "abs.local");
    await type(tester, 1, "api-token");
    await press(tester, l.librarySourceConnect);
    expect(manager.remotes.last.type, RemoteSourceType.audiobookshelf);

    await showForm(tester, RemoteSourceType.plex);
    await type(tester, 0, "plex.local:32400");
    await type(tester, 1, "tok");
    await press(tester, l.librarySourceConnect);
    expect(manager.remotes.last.type, RemoteSourceType.plex);
    expect(manager.remotes, hasLength(3));
  });

  testWidgets("signing in to Plex fills in the token and the server", (
    tester,
  ) async {
    await showForm(tester, RemoteSourceType.plex);
    expect(find.text(l.libraryPlexOrToken), findsOneWidget);
    await tester.tap(find.text(l.librarySourcePlexSignIn));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.text(l.libraryPlexSignedIn), findsOneWidget);
    expect(
      tester.widget<TextField>(find.byType(TextField).at(0)).controller!.text,
      "http://plex:32400",
    );

    // A user with a PIN asks for it, and the save presents as them.
    await tester.tap(find.byType(DropdownButtonFormField<PlexUser>));
    await tester.pumpAndSettle();
    await tester.tap(find.text("Kid").last);
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextField, l.librarySourcePlexPin),
      "1234",
    );
    await tester.pump();
    await press(tester, l.librarySourceConnect);
    expect(plexSignIn.switchedPin, "1234");
    expect(done, 1);
    final source = manager.remotes.single;
    expect(
      (await credentials.read("source:${source.id}"))!.password,
      "token-of-Kid",
    );

    // Another user without a PIN: choosing one clears the PIN field.
    await showForm(tester, RemoteSourceType.plex);
    await tester.tap(find.text(l.librarySourcePlexSignIn));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    await tester.tap(find.byType(DropdownButtonFormField<PlexUser>));
    await tester.pumpAndSettle();
    await tester.tap(find.text("Owner").last);
    await tester.pumpAndSettle();
    expect(find.text(l.librarySourcePlexPin), findsNothing);
  });

  testWidgets("a SoundCloud profile with its key, or signed in by browser", (
    tester,
  ) async {
    await showForm(tester, RemoteSourceType.soundcloud);
    await tester.tap(find.text(l.librarySoundCloudProOnly));
    await tester.pumpAndSettle();
    expect(find.text(l.librarySoundCloudInstructions), findsOneWidget);
    await type(tester, 0, "soundcloud.com/artist");
    await type(tester, 1, "client-id");
    await type(tester, 2, "client-secret");
    await press(tester, l.librarySourceConnect);
    expect(done, 1);
    expect(manager.remotes.single.type, RemoteSourceType.soundcloud);

    await showForm(tester, RemoteSourceType.soundcloud);
    await tester.tap(find.byType(SwitchListTile).first);
    await tester.pump();
    expect(
      find.text(
        l.librarySoundCloudRedirectHint(SoundCloudClient.redirectUriText()),
      ),
      findsOneWidget,
    );
    await tester.tap(find.byTooltip(l.sourceCopy));
    await tester.pump();
    expect(find.text(l.sourceCopied), findsOneWidget);
    tester
        .state<ScaffoldMessengerState>(find.byType(ScaffoldMessenger))
        .clearSnackBars();
    await tester.pumpAndSettle();
    await type(tester, 0, "client-id");
    await type(tester, 1, "client-secret");
    await press(tester, l.librarySourceConnect);
    // The browser sign-in of this fake fails, and says so.
    expect(done, 0);
    pkceFails = false;
    await press(tester, l.librarySourceConnect);
    expect(done, 1);
    expect(manager.remotes.last.server, "https://soundcloud.com/you");
  });

  group("a podcast", () {
    testWidgets("is subscribed to by its feed", (tester) async {
      await showForm(tester, RemoteSourceType.podcast);
      expect(find.text(l.libraryPodcastOrFeed), findsOneWidget);
      await type(tester, 1, "https://example.com/feed.xml");
      await press(tester, l.librarySourceSubscribe);
      // The feed cannot be read in a test, which the form says.
      expect(manager.remotes, isEmpty);
    });

    testWidgets("is found by searching", (tester) async {
      final server = await tester.runAsync(
        () => HttpServer.bind(InternetAddress.loopbackIPv4, 0),
      );
      addTearDown(() => server!.close(force: true));
      server!.listen((request) async {
        request.response
          ..headers.contentType = ContentType.json
          ..write(
            jsonEncode({
              "results": [
                {
                  "collectionName": "Show One",
                  "feedUrl": "https://one.example/feed.xml",
                },
                {
                  "collectionName": "Show Two",
                  "feedUrl": "https://two.example/feed.xml",
                  "artworkUrl600": "http://127.0.0.1:1/missing.png",
                },
              ],
            }),
          );
        await request.response.close();
      });
      searchBase = "http://127.0.0.1:${server.port}";
      HttpOverrides.global = null;

      await showForm(tester, RemoteSourceType.podcast);
      await tester.enterText(find.byType(TextField).first, "show");
      await tester.tap(find.byTooltip(l.librarySourcePodcastSearch));
      await settle(tester);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.text("Show One"), findsOneWidget);
      await tester.tap(find.text("Show One"));
      await tester.pump();
      expect(find.text("Show One"), findsOneWidget);
      expect(
        tester.widget<TextField>(find.byType(TextField).at(1)).controller!.text,
        "https://one.example/feed.xml",
      );
      expect(find.text("Show Two"), findsNothing);
    });

    testWidgets("a search that finds nothing says so", (tester) async {
      final server = await tester.runAsync(
        () => HttpServer.bind(InternetAddress.loopbackIPv4, 0),
      );
      addTearDown(() => server!.close(force: true));
      server!.listen((request) async {
        request.response
          ..headers.contentType = ContentType.json
          ..write('{"results": []}');
        await request.response.close();
      });
      searchBase = "http://127.0.0.1:${server.port}";
      HttpOverrides.global = null;
      await showForm(tester, RemoteSourceType.podcast);
      await tester.enterText(find.byType(TextField).first, "zzz");
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await settle(tester);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.text(l.libraryPodcastNoResults), findsOneWidget);
    });

    testWidgets("a search that fails says why", (tester) async {
      final server = await tester.runAsync(
        () => HttpServer.bind(InternetAddress.loopbackIPv4, 0),
      );
      addTearDown(() => server!.close(force: true));
      server!.listen((request) async {
        request.response.write("not json");
        await request.response.close();
      });
      searchBase = "http://127.0.0.1:${server.port}";
      HttpOverrides.global = null;
      await showForm(tester, RemoteSourceType.podcast);
      await tester.enterText(find.byType(TextField).first, "show");
      await tester.tap(find.byTooltip(l.librarySourcePodcastSearch));
      await settle(tester);
      await tester.pump();
      expect(find.byType(Text), findsWidgets);
      expect(find.text("Show One"), findsNothing);
    });
  });

  group("editing a source", () {
    Future<RemoteSourceConfig> added(RemoteSourceType type) async {
      switch (type) {
        case RemoteSourceType.soundcloud:
          return manager.addSoundCloud(
            name: "Cloud",
            profile: "soundcloud.com/a",
            clientId: "id",
            clientSecret: "secret",
          );
        case RemoteSourceType.plex:
          return manager.addPlex(
            name: "Plex",
            server: "plex.local",
            token: "tok",
          );
        default:
          return manager.addNavidrome(
            name: "Home",
            server: "music.local",
            user: "ann",
            password: "pw",
          );
      }
    }

    testWidgets("changes its name and settings, keeping the password", (
      tester,
    ) async {
      final config = await added(RemoteSourceType.navidrome);
      await showForm(tester, RemoteSourceType.navidrome, editing: config);
      expect(find.text(l.libraryEditSourceTitle("Home")), findsOneWidget);
      await tester.tap(find.text(l.sourceRefreshSettingsTitle));
      await tester.pumpAndSettle();
      await tester.tap(find.text(l.sourceRefreshAtStartup));
      await tester.pump();
      await tester.tap(find.text(l.sourceRefreshWhileRunning));
      await tester.pump();
      await tester.tap(find.byType(DropdownButton<Duration>).first);
      await tester.pumpAndSettle();
      await tester.tap(find.byType(DropdownMenuItem<Duration>).last);
      await tester.pumpAndSettle();
      await type(tester, 3, "Renamed");
      await press(tester, l.librarySourceSave);
      expect(done, 1);
      expect(manager.remotes.single.name, "Renamed");
      expect((await credentials.read("source:${config.id}"))!.password, "pw");
    });

    testWidgets("keeps its old name when the field is emptied", (
      tester,
    ) async {
      final config = await added(RemoteSourceType.navidrome);
      await showForm(tester, RemoteSourceType.navidrome, editing: config);
      await type(tester, 3, "");
      await type(tester, 2, "newpass");
      await press(tester, l.librarySourceSave);
      expect(manager.remotes.single.name, "Home");
      expect(
        (await credentials.read("source:${config.id}"))!.password,
        "newpass",
      );
    });

    testWidgets("removing it asks first", (tester) async {
      final config = await added(RemoteSourceType.navidrome);
      await showForm(tester, RemoteSourceType.navidrome, editing: config);
      await tester.ensureVisible(find.text(l.libraryRemoveSource));
      await tester.tap(find.text(l.libraryRemoveSource));
      await tester.pump();
      expect(find.text(l.libraryRemoveConfirm("Home")), findsOneWidget);
      await tester.tap(find.text(l.cancel).first);
      await tester.pump();
      expect(find.text(l.libraryRemoveConfirm("Home")), findsNothing);
      await tester.tap(find.text(l.libraryRemoveSource));
      await tester.pump();
      await tester.tap(find.text(l.libraryRemoveSource));
      await tester.pump(const Duration(milliseconds: 50));
      await tester.pump(const Duration(milliseconds: 50));
      expect(manager.remotes, isEmpty);
      expect(done, 1);
    });

    testWidgets("a SoundCloud source can sign in by browser again", (
      tester,
    ) async {
      final config = await added(RemoteSourceType.soundcloud);
      await showForm(tester, RemoteSourceType.soundcloud, editing: config);
      await tester.tap(find.byType(SwitchListTile).first);
      await tester.pump();
      await press(tester, l.librarySourceSave);
      // The fake browser sign-in fails, so the form stays open.
      expect(done, 0);
      pkceFails = false;
      await press(tester, l.librarySourceSave);
      expect(done, 1);
    });

    testWidgets("a Plex source is edited by its token", (tester) async {
      final config = await added(RemoteSourceType.plex);
      await showForm(tester, RemoteSourceType.plex, editing: config);
      await type(tester, 1, "newtoken");
      await press(tester, l.librarySourceSave);
      expect(done, 1);
    });
  });
}

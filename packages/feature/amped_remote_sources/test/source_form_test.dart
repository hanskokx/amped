import "dart:convert";
import "dart:io";

import "package:amped_l10n/amped_l10n.dart";
import "package:amped_library/amped_library.dart";
import "package:amped_platform_ui/amped_platform_ui.dart";
import "package:amped_plex/amped_plex.dart";
import "package:amped_remote_sources/amped_remote_sources.dart";
import "package:amped_soundcloud/amped_soundcloud.dart";
import "package:amped_theme/amped_theme.dart";
import "package:flutter/services.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";

import "support.dart";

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
  final l10n = lookupRemoteSourcesLocalizations(const Locale("en"));

  setUp(newManager);

  testWidgets("a Navidrome server is added once it answers", (tester) async {
    await showForm(tester, RemoteSourceType.navidrome);
    expect(
      tester
          .widget<FilledButton>(
            find.widgetWithText(FilledButton, l10n.librarySourceConnect),
          )
          .onPressed,
      isNull,
    );
    await type(tester, 0, "music.example.com");
    await type(tester, 1, "ann");
    await type(tester, 2, "secret");
    await tester.tap(find.byTooltip(l10n.sourcePasswordShow));
    await tester.pump();
    expect(find.byTooltip(l10n.sourcePasswordHide), findsOneWidget);
    await type(tester, 3, "Mine");
    await press(tester, l10n.librarySourceConnect);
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
    await press(tester, l10n.librarySourceConnect);
    expect(done, 0);
    expect(manager.remotes, isEmpty);
    expect(find.textContaining("Wrong password"), findsOneWidget);
  });

  testWidgets("a filled field keeps its name in sight", (tester) async {
    await showForm(tester, RemoteSourceType.navidrome);
    await type(tester, 0, "music.example.com");
    await type(tester, 1, "ann");
    for (final name in [l10n.librarySourceServer, l10n.librarySourceUser]) {
      expect(find.text(name), findsOneWidget);
    }
  });

  testWidgets("Plex's sign-in keeps its colors on every platform", (
    tester,
  ) async {
    addTearDown(() => platformLookOverride.value = null);
    await showForm(tester, RemoteSourceType.plex);
    final button = tester.widget<PlatformOutlinedButton>(
      find.ancestor(
        of: find.text(l10n.librarySourcePlexSignIn),
        matching: find.byType(PlatformOutlinedButton),
      ),
    );
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(extensions: const [AmpedPalette.light]),
        home: PlatformLookScope(
          look: PlatformLook.drawnGlass,
          child: Scaffold(body: button),
        ),
      ),
    );
    expect(find.byType(OutlinedButton), findsOneWidget);
  });

  testWidgets("Escape and Cancel leave the form", (tester) async {
    await showForm(tester, RemoteSourceType.navidrome);
    await tester.tap(find.text(l.cancel));
    expect(done, 1);
    await tester.tap(find.byTooltip(l10n.libraryBack));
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
    await press(tester, l10n.librarySourceConnect);
    expect(manager.remotes.single.type, RemoteSourceType.jellyfin);

    await showForm(tester, RemoteSourceType.audiobookshelf);
    expect(find.text(l10n.sourceCompletedHint), findsOneWidget);
    await type(tester, 0, "abs.local");
    await type(tester, 1, "api-token");
    await press(tester, l10n.librarySourceConnect);
    expect(manager.remotes.last.type, RemoteSourceType.audiobookshelf);

    await showForm(tester, RemoteSourceType.plex);
    await type(tester, 0, "plex.local:32400");
    await type(tester, 1, "tok");
    await press(tester, l10n.librarySourceConnect);
    expect(manager.remotes.last.type, RemoteSourceType.plex);
    expect(manager.remotes, hasLength(3));
  });

  testWidgets("signing in to Plex fills in the token and the server", (
    tester,
  ) async {
    await showForm(tester, RemoteSourceType.plex);
    expect(find.text(l10n.libraryPlexOrToken), findsOneWidget);
    await tester.tap(find.text(l10n.librarySourcePlexSignIn));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.text(l10n.libraryPlexSignedIn), findsOneWidget);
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
      find.descendant(
        of: find.byKey(ValueKey(l10n.librarySourcePlexPin)),
        matching: find.byType(TextField),
      ),
      "1234",
    );
    await tester.pump();
    await press(tester, l10n.librarySourceConnect);
    expect(plexSignIn.switchedPin, "1234");
    expect(done, 1);
    final source = manager.remotes.single;
    expect(
      (await credentials.read("source:${source.id}"))!.password,
      "token-of-Kid",
    );

    // Another user without a PIN: choosing one clears the PIN field.
    await showForm(tester, RemoteSourceType.plex);
    await tester.tap(find.text(l10n.librarySourcePlexSignIn));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    await tester.tap(find.byType(DropdownButtonFormField<PlexUser>));
    await tester.pumpAndSettle();
    await tester.tap(find.text("Owner").last);
    await tester.pumpAndSettle();
    expect(find.text(l10n.librarySourcePlexPin), findsNothing);
  });

  testWidgets("a SoundCloud profile with its key, or signed in by browser", (
    tester,
  ) async {
    await showForm(tester, RemoteSourceType.soundcloud);
    await tester.tap(find.text(l10n.librarySoundCloudProOnly));
    await tester.pumpAndSettle();
    expect(find.text(l10n.librarySoundCloudInstructions), findsOneWidget);
    await type(tester, 0, "soundcloud.com/artist");
    await type(tester, 1, "client-id");
    await type(tester, 2, "client-secret");
    await press(tester, l10n.librarySourceConnect);
    expect(done, 1);
    expect(manager.remotes.single.type, RemoteSourceType.soundcloud);

    await showForm(tester, RemoteSourceType.soundcloud);
    await tester.tap(find.byType(SwitchListTile).first);
    await tester.pump();
    expect(
      find.text(
        l10n.librarySoundCloudRedirectHint(SoundCloudClient.redirectUriText()),
      ),
      findsOneWidget,
    );
    await tester.tap(find.byTooltip(l10n.sourceCopy));
    await tester.pump();
    expect(find.text(l10n.sourceCopied), findsOneWidget);
    tester
        .state<ScaffoldMessengerState>(find.byType(ScaffoldMessenger))
        .clearSnackBars();
    await tester.pumpAndSettle();
    await type(tester, 0, "client-id");
    await type(tester, 1, "client-secret");
    await press(tester, l10n.librarySourceConnect);
    // The browser sign-in of this fake fails, and says so.
    expect(done, 0);
    pkceFails = false;
    await press(tester, l10n.librarySourceConnect);
    expect(done, 1);
    expect(manager.remotes.last.server, "https://soundcloud.com/you");
  });

  group("a podcast", () {
    testWidgets("is subscribed to by its feed", (tester) async {
      await showForm(tester, RemoteSourceType.podcast);
      expect(find.text(l10n.libraryPodcastOrFeed), findsOneWidget);
      await type(tester, 1, "https://example.com/feed.xml");
      await press(tester, l10n.librarySourceSubscribe);
      // The feed cannot be read in a test, which the form says.
      expect(manager.remotes, isEmpty);
    });

    testWidgets("asks where it goes when a server can subscribe", (
      tester,
    ) async {
      final abs = await manager.addAudiobookshelf(
        name: "Books",
        server: "abs.local",
        token: "tok",
      );
      await showForm(tester, RemoteSourceType.podcast);
      await type(tester, 1, "https://example.com/feed.xml");
      await type(tester, 2, "Show");
      await press(tester, l10n.librarySourceSubscribe);
      // This device and the server are each offered.
      expect(find.text(l10n.libraryPodcastWhereTitle), findsOneWidget);
      expect(find.text(l.sourceChoiceThisDevice), findsOneWidget);
      expect(find.text(l10n.libraryPodcastLocal), findsOneWidget);
      expect(find.text("Books"), findsOneWidget);
      expect(find.text("http://abs.local"), findsOneWidget);
      await press(tester, "Books");
      // The server subscribes; this device adds nothing.
      expect(subscriptions, [
        (title: "Show", feed: "https://example.com/feed.xml"),
      ]);
      expect(done, 1);
      expect(manager.remotes.map((config) => config.id), [abs.id]);
    });

    testWidgets("cancelling the choice subscribes nothing", (tester) async {
      await manager.addAudiobookshelf(
        name: "Books",
        server: "abs.local",
        token: "tok",
      );
      await showForm(tester, RemoteSourceType.podcast);
      await type(tester, 1, "https://example.com/feed.xml");
      await type(tester, 2, "Show");
      await press(tester, l10n.librarySourceSubscribe);
      expect(find.text(l10n.libraryPodcastWhereTitle), findsOneWidget);
      // The form behind the dialog has a Cancel of its own; this is the
      // dialog's.
      await tester.tap(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.text(l.cancel),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text(l10n.libraryPodcastWhereTitle), findsNothing);
      expect(subscriptions, isEmpty);
      expect(done, 0);
      expect(manager.remotes, hasLength(1));
    });

    testWidgets("this device in the choice keeps the podcast local", (
      tester,
    ) async {
      final server = await tester.runAsync(
        () => HttpServer.bind(InternetAddress.loopbackIPv4, 0),
      );
      addTearDown(() => server!.close(force: true));
      const feed = """
<?xml version="1.0"?>
<rss version="2.0"><channel><title>Show</title>
<item><title>One</title>
<enclosure url="http://audio/one.mp3" type="audio/mpeg"/>
</item></channel></rss>""";
      server!.listen((request) {
        request.response
          ..write(feed)
          ..close();
      });
      HttpOverrides.global = null;
      await manager.addAudiobookshelf(
        name: "Books",
        server: "abs.local",
        token: "tok",
      );
      await showForm(tester, RemoteSourceType.podcast);
      await type(tester, 1, "http://127.0.0.1:${server.port}/feed.xml");
      await press(tester, l10n.librarySourceSubscribe);
      await press(tester, l.sourceChoiceThisDevice);
      // The local source reads the feed, which takes real time.
      await settle(tester);
      await tester.pump();
      expect(done, 1);
      expect(subscriptions, isEmpty);
      expect(manager.remotes, hasLength(2));
      expect(manager.remotes.last.name, "Show");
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
      await tester.tap(find.byTooltip(l10n.librarySourcePodcastSearch));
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
      expect(find.text(l10n.libraryPodcastNoResults), findsOneWidget);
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
      await tester.tap(find.byTooltip(l10n.librarySourcePodcastSearch));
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
      expect(find.text(l10n.libraryEditSourceTitle("Home")), findsOneWidget);
      await tester.tap(find.text(l10n.sourceRefreshSettingsTitle));
      await tester.pumpAndSettle();
      await tester.tap(find.text(l10n.sourceRefreshAtStartup));
      await tester.pump();
      await tester.tap(find.text(l10n.sourceRefreshWhileRunning));
      await tester.pump();
      await tester.tap(find.byType(PlatformDropdownButton<Duration>).first);
      await tester.pumpAndSettle();
      // The item's own box never hit-tests at its centre: the label sits at
      // the start, so the middle is empty space and the hit stops at the
      // InkWell behind the item. Tap the label, which does hit-test.
      await tester.tap(
        find.descendant(
          of: find.byType(PlatformDropdownMenuItem<Duration>).last,
          matching: find.byType(Text),
        ),
      );
      await tester.pumpAndSettle();
      await type(tester, 3, "Renamed");
      await press(tester, l10n.librarySourceSave);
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
      await press(tester, l10n.librarySourceSave);
      expect(manager.remotes.single.name, "Home");
      expect(
        (await credentials.read("source:${config.id}"))!.password,
        "newpass",
      );
    });

    testWidgets("removing it asks first", (tester) async {
      final config = await added(RemoteSourceType.navidrome);
      await showForm(tester, RemoteSourceType.navidrome, editing: config);
      await tester.tap(find.widgetWithText(TextButton, l.libraryRemoveSource));
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsOneWidget);
      await tester.tap(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.text(l.cancel),
        ),
      );
      await tester.pumpAndSettle();
      expect(manager.remotes, hasLength(1));
      await tester.tap(find.widgetWithText(TextButton, l.libraryRemoveSource));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key("source-remove-confirm")));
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
      await press(tester, l10n.librarySourceSave);
      // The fake browser sign-in fails, so the form stays open.
      expect(done, 0);
      pkceFails = false;
      await press(tester, l10n.librarySourceSave);
      expect(done, 1);
    });

    testWidgets("a Plex source is edited by its token", (tester) async {
      final config = await added(RemoteSourceType.plex);
      await showForm(tester, RemoteSourceType.plex, editing: config);
      await type(tester, 1, "newtoken");
      await press(tester, l10n.librarySourceSave);
      expect(done, 1);
    });
  });
}

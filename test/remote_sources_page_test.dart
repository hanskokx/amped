import "package:amped/src/features/preferences/preferences_navigation.dart";
import "package:amped/src/features/preferences/screens/preferences_layout.dart";
import "package:amped/src/features/preferences/screens/preferences_sidebar.dart";
import "package:amped_l10n/amped_l10n.dart";
import "package:amped_library/amped_library.dart";
import "package:amped_media_source/amped_media_source.dart";
import "package:amped_plex/amped_plex.dart";
import "package:amped_remote_sources/amped_remote_sources.dart";
import "package:amped_storage/amped_storage.dart";
import "package:flutter/services.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";

import "preferences_test_registry.dart";

KeyValueStore settings = MemoryKeyValueStore();

/// A server that is reachable unless [failure] says why not.
class _Remote implements RemoteLibrarySource {
  _Remote(this.failure);

  final String? failure;

  @override
  Future<void> check() async {
    if (failure != null) throw RemoteAuthException(failure!);
  }

  @override
  Future<void> load(
    void Function(List<TrackTags> tracks) add,
    bool Function() isCancelled,
  ) async {}

  @override
  Future<void> loadVideos(
    void Function(List<TrackTags> videos) add,
    bool Function() isCancelled,
  ) async {}

  @override
  String? coverUrl(String id) => null;

  @override
  String streamUrl(String id) => id;

  @override
  void close() {}
}

class _MemoryStore implements RemoteCredentialStore {
  final Map<String, RemoteLogin> logins = {};

  @override
  Future<RemoteLogin?> read(String server) async => logins[server];

  @override
  Future<void> write(String server, RemoteLogin login) async =>
      logins[server] = login;

  @override
  Future<void> delete(String server) async => logins.remove(server);
}

/// A plex.tv that approves at once and has a Plex Home of two users, the
/// second of them behind the PIN 1234.
class _FakePlexSignIn extends PlexSignIn {
  /// Whether the account has a Plex Home; set by a test.
  static bool home = true;

  @override
  Future<String> signIn(
    BrowserOpener opener, {
    Duration interval = const Duration(seconds: 2),
    Duration timeout = const Duration(minutes: 5),
  }) async => "account-token";

  @override
  Future<List<String>> servers(String token) async => const [];

  @override
  Future<List<PlexUser>> homeUsers(String token) async => home
      ? const [
          PlexUser(uuid: "u1", name: "Dad"),
          PlexUser(uuid: "u2", name: "Kid", protected: true),
        ]
      : const [PlexUser(uuid: "u1", name: "Dad")];

  @override
  Future<String> switchUser(
    String token,
    PlexUser user, {
    String? pin,
  }) async {
    if (user.protected && pin != "1234") {
      throw const PlexException("Wrong PIN for that user.");
    }
    return "${user.name.toLowerCase()}-token";
  }
}

void main() {
  late _MemoryStore store;
  late LibrarySourceManager sources;
  String? failure;

  setUp(() {
    settings = MemoryKeyValueStore();
    failure = null;
    store = _MemoryStore();
    sources = LibrarySourceManager(
      store: settings,
      local: MediaLibrary(readTags: (files) async => const []),
      credentials: store,
      remoteFactory: (config, password) => _Remote(failure),
    );
  });

  tearDown(() => sources.dispose());

  Future<void> pump(WidgetTester tester) => tester.pumpWidget(
    MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(body: RemoteSourcesView(sources: sources)),
    ),
  );

  Future<void> addServer() => sources.addNavidrome(
    name: "Home",
    server: "https://music.example.com",
    user: "alice",
    password: "secret",
  );

  Finder field(String label) => find.descendant(
    of: find.byKey(ValueKey(label)),
    matching: find.byType(TextField),
  );

  bool enabled(WidgetTester tester, String label) => tester
      .widget<ButtonStyleButton>(
        find.ancestor(
          of: find.text(label),
          matching: find.bySubtype<ButtonStyleButton>(),
        ),
      )
      .enabled;

  testWidgets("with no sources, the kinds to add are offered at once", (
    tester,
  ) async {
    await pump(tester);

    expect(find.text("No remote sources added."), findsNothing);
    for (final type in RemoteSourceType.values) {
      expect(find.byKey(ValueKey(type)), findsOneWidget);
    }
    expect(find.text("Add source"), findsNothing);
  });

  for (final height in [800.0, 360.0]) {
    testWidgets("Tab goes from field to field beside the sidebar at $height", (
      tester,
    ) async {
      tester.view.physicalSize = Size(800, height);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          home: Scaffold(
            body: PreferencesLayout(
              sidebar: PreferencesSidebar(
                navigation: PreferencesNavigation(),
                registry: testPreferencePages(),
              ),
              page: RemoteSourcesView(sources: sources),
            ),
          ),
        ),
      );
      // The page's header sits above the kinds, so at a low height the one
      // wanted is scrolled to first.
      await tester.ensureVisible(
        find.byKey(const ValueKey(RemoteSourceType.jellyfin)),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey(RemoteSourceType.jellyfin)));
      await tester.pumpAndSettle();

      String focused() {
        final context = FocusManager.instance.primaryFocus!.context!;
        if (context.findAncestorWidgetOfExactType<TextField>() != null) {
          // The row around a field names it.
          String? name;
          context.visitAncestorElements((element) {
            if (element.widget case Semantics(:final properties)) {
              name = properties.label;
            }
            return name == null;
          });
          return name!;
        }
        final tile = context.findAncestorWidgetOfExactType<ListTile>();
        return "other: ${(tile?.title as Text?)?.data ?? context.widget}";
      }

      final order = [focused()];
      for (var i = 0; i < 3; i++) {
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pumpAndSettle();
        order.add(focused());
      }

      expect(order, [
        "Server address",
        "Username",
        "Password",
        "Name (optional)",
      ]);
    });
  }

  testWidgets("servers are listed under Remote sources, with no Local group "
      "when there is nothing local", (tester) async {
    await addServer();
    await pump(tester);

    expect(find.text("Remote sources"), findsOneWidget);
    expect(find.text("Local sources"), findsNothing);
    expect(find.text("Home"), findsOneWidget);
  });

  testWidgets("a source of this device is listed apart from the servers", (
    tester,
  ) async {
    await addServer();
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: RemoteSourcesView(
            sources: sources,
            localSources: const [
              ListTile(title: Text("Device library")),
              ListTile(title: Text("Another library")),
            ],
          ),
        ),
      ),
    );

    final local = tester.getTopLeft(find.text("Local sources")).dy;
    final device = tester.getTopLeft(find.text("Device library")).dy;
    final remote = tester.getTopLeft(find.text("Remote sources")).dy;
    final server = tester.getTopLeft(find.text("Home")).dy;
    // Local first, its source under it; then the remote ones.
    expect(local, lessThan(device));
    expect(device, lessThan(remote));
    expect(remote, lessThan(server));
  });

  testWidgets(
    "on a phone, its one local source is under a heading, not in a second card",
    (
      tester,
    ) async {
      await addServer();
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: RemoteSourcesView(
              sources: sources,
              handheld: true,
              localSources: const [ListTile(title: Text("Device library"))],
            ),
          ),
        ),
      );

      expect(find.text("Device library"), findsOneWidget);
      expect(find.text("Local sources"), findsOneWidget);
      expect(find.text("Remote sources"), findsOneWidget);
    },
  );

  testWidgets("a source is picked, filled in and added", (tester) async {
    await addServer();
    await pump(tester);

    await tester.tap(find.text("Add source"));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey(RemoteSourceType.jellyfin)));
    await tester.pump();
    expect(find.text("Add Jellyfin"), findsOneWidget);
    expect(enabled(tester, "Connect"), isFalse);

    await tester.enterText(field("Server address"), "http://media.local:8096");
    await tester.enterText(field("Username"), "bob");
    await tester.enterText(field("Password"), "pw");
    await tester.pump();
    expect(enabled(tester, "Connect"), isTrue);

    await tester.tap(find.text("Connect"));
    await tester.pumpAndSettle();

    expect(sources.remotes.map((r) => r.type), [
      RemoteSourceType.navidrome,
      RemoteSourceType.jellyfin,
    ]);
    expect(find.text("Media Sources"), findsOneWidget);
  });

  testWidgets("going back from a new source returns to the kinds", (
    tester,
  ) async {
    await addServer();
    await pump(tester);
    await tester.tap(find.text("Add source"));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey(RemoteSourceType.plex)));
    await tester.pump();

    await tester.tap(find.byTooltip("Back"));
    await tester.pump();
    expect(find.text("Choose what to add"), findsOneWidget);

    await tester.tap(find.byTooltip("Back"));
    await tester.pump();
    expect(find.text("Home"), findsOneWidget);
  });

  testWidgets("a failure keeps the form open and says why", (tester) async {
    await addServer();
    failure = "Wrong username or password.";
    await pump(tester);

    await tester.tap(find.text("Home"));
    await tester.pump();
    expect(find.text("Edit Home"), findsOneWidget);
    await tester.enterText(field("Password"), "wrong");
    await tester.pump();
    await tester.tap(find.text("Save"));
    await tester.pumpAndSettle();

    // What the server said, as it said it.
    expect(find.text("Wrong username or password."), findsOneWidget);
    expect(find.text("Edit Home"), findsOneWidget);
  });

  testWidgets("Escape leaves the form without saving", (tester) async {
    await addServer();
    await pump(tester);
    await tester.tap(find.byTooltip("Edit"));
    await tester.pump();
    await tester.pump();

    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pump();

    expect(find.text("Edit Home"), findsNothing);
    expect(find.text("Home"), findsOneWidget);
  });

  testWidgets("removing a source is done from its settings, and asks first", (
    tester,
  ) async {
    await addServer();
    await pump(tester);

    // The list has no button to remove with.
    expect(find.byTooltip("Remove"), findsNothing);
    await tester.tap(find.byTooltip("Edit"));
    await tester.pumpAndSettle();
    await tester.tap(find.text("Remove"));
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.text("Cancel"),
      ),
    );
    await tester.pumpAndSettle();
    expect(sources.remotes, hasLength(1));

    await tester.tap(find.text("Remove"));
    await tester.pumpAndSettle();
    expect(
      find.text("Remove Home? Its saved sign-in is forgotten."),
      findsOneWidget,
    );
    await tester.tap(find.byKey(const Key("source-remove-confirm")));
    await tester.pumpAndSettle();

    expect(sources.remotes, isEmpty);
    expect(store.logins, isEmpty);
  });

  group("signing in to Plex again", () {
    late LibrarySourceManager plex;

    setUp(() async {
      _FakePlexSignIn.home = true;
      plex = LibrarySourceManager(
        store: settings,
        local: MediaLibrary(readTags: (files) async => const []),
        credentials: store,
        remoteFactory: (config, password) => _Remote(null),
        plexSignIn: _FakePlexSignIn.new,
      );
      await plex.addPlex(
        name: "Plex",
        server: "http://plex.local:32400",
        token: "stale",
      );
    });

    tearDown(() => plex.dispose());

    Future<void> openForm(WidgetTester tester) => tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: RemoteSourcesView(
            sources: plex,
            startEditing: plex.remotes.single,
          ),
        ),
      ),
    );

    Future<void> signIn(WidgetTester tester) async {
      await tester.tap(find.text("Sign in with Plex"));
      await tester.pumpAndSettle();
    }

    Future<void> presentAs(WidgetTester tester, String user) async {
      await tester.tap(
        find.descendant(
          of: find.byKey(const ValueKey("Present as")),
          matching: find.bySubtype<DropdownButtonFormField<Object?>>(),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text(user).last);
      await tester.pumpAndSettle();
    }

    testWidgets("an account with no Home users is offered no user to pick", (
      tester,
    ) async {
      _FakePlexSignIn.home = false;
      await openForm(tester);
      await tester.pumpAndSettle();

      expect(find.text("Present as"), findsNothing);
      await signIn(tester);
      expect(find.text("Present as"), findsNothing);
    });

    testWidgets("a Plex Home is offered at once, with no sign-in", (
      tester,
    ) async {
      await openForm(tester);
      await tester.pumpAndSettle();

      expect(find.text("Present as"), findsOneWidget);
      await presentAs(tester, "Dad");
      await tester.tap(find.text("Save"));
      await tester.pumpAndSettle();

      expect(store.logins.values.single.password, "dad-token");
      expect(plex.remotes.single.account, "Dad");
    });

    testWidgets("keeps the account's token when no Home user is picked", (
      tester,
    ) async {
      await openForm(tester);
      await signIn(tester);

      await tester.tap(find.text("Save"));
      await tester.pumpAndSettle();

      expect(store.logins.values.single.password, "account-token");
    });

    testWidgets("takes the token of the Home user picked, with their PIN", (
      tester,
    ) async {
      await openForm(tester);
      await signIn(tester);

      await presentAs(tester, "Kid");
      await tester.enterText(field("PIN"), "1234");
      await tester.tap(find.text("Save"));
      await tester.pumpAndSettle();

      expect(store.logins.values.single.password, "kid-token");
    });

    testWidgets("a wrong PIN says so, and changes nothing", (tester) async {
      await openForm(tester);
      await signIn(tester);

      await presentAs(tester, "Kid");
      await tester.enterText(field("PIN"), "0000");
      await tester.tap(find.text("Save"));
      await tester.pumpAndSettle();

      expect(find.text("Wrong PIN for that user."), findsOneWidget);
      expect(store.logins.values.single.password, "stale");
    });
  });
}

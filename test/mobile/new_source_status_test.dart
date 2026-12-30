import "dart:async";

import "package:amped/src/mobile/mobile_library_view.dart";
import "package:amped/src/mobile/mobile_services.dart";
import "package:amped/src/mobile/mobile_shell.dart";
import "package:amped/src/player/audio_engine.dart";
import "package:amped/src/player/player_assembly.dart";
import "package:amped_classic_skin/amped_classic_skin.dart";
import "package:amped_core/amped_core.dart";
import "package:amped_l10n/amped_l10n.dart";
import "package:amped_library/amped_library.dart";
import "package:amped_library_browser/amped_library_browser.dart";
import "package:amped_media_source/amped_media_source.dart";
import "package:amped_playlist/amped_playlist.dart";
import "package:amped_skin/amped_skin.dart";
import "package:amped_skins/amped_skins.dart";
import "package:amped_storage/amped_storage.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";

import "test_persistence.dart";

KeyValueStore settings = MemoryKeyValueStore();

class _Skins extends ChangeNotifier implements SkinManager {
  _Skins(this.current);

  @override
  final Skin current;

  @override
  void followShades(bool Function(SkinWindow window) isShaded) =>
      current.followShades(isShaded);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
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

/// A server whose songs are asked for once [release] is called, or that
/// fails when [failWith] is set.
class _Server implements RemoteLibrarySource {
  static int loads = 0;
  static Completer<void> gate = Completer<void>();
  static Exception? failWith;

  @override
  Future<void> check() async {}

  @override
  Future<void> load(
    void Function(List<TrackTags> tracks) add,
    bool Function() isCancelled,
  ) async {
    loads++;
    await gate.future;
    if (failWith != null) throw failWith!;
    add([
      TrackTags(
        SourceLocation.build("x", "a"),
        artist: "Band",
        album: "Record",
        title: "Anthem",
        trackNumber: 1,
      ),
    ]);
  }

  @override
  void close() {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  late MobileShell shell;
  late LibrarySourceManager sources;
  late AppLocalizations text;
  final libraryText = lookupLibraryBrowserLocalizations(const Locale("en"));

  setUp(() async {
    if (Injector.instance.isRegistered<KeyValueStore>()) {
      await Injector.instance.unregister<KeyValueStore>();
    }
    Injector.instance.registerSingleton<KeyValueStore>(MemoryKeyValueStore());
    settings = MemoryKeyValueStore();
    _Server.loads = 0;
    _Server.gate = Completer<void>();
    _Server.failWith = null;
    text = await AppLocalizations.delegate.load(const Locale("en"));
    sources = LibrarySourceManager(
      store: settings,
      local: MediaLibrary(),
      credentials: _Credentials(),
      remoteFactory: (config, password) => _Server(),
    );
    final phonePlayer = PlayerAssembly.create(
      store: MemoryKeyValueStore(),
      engine: AudioEngine(),
      playlist: Playlist()..tagCache = MemoryTagCache(),
    );
    MobileServices.register(player: phonePlayer, sources: sources);
    shell = MobileShell(
      player: phonePlayer,
      skins: _Skins(
        ClassicSkin(const SkinInfo(name: "Base"), await loadBaseSkin()),
      ),
      localizations: text,
      persistence: scratchPersistence(phonePlayer),
    );
  });

  Future<void> pump(WidgetTester tester) async {
    tester.view.physicalSize = const Size(390, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        navigatorKey: shell.navigatorKey,
        scaffoldMessengerKey: shell.messengerKey,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: Align(
            alignment: Alignment.topLeft,
            child: SizedBox.fromSize(
              size: const Size(390, 700),
              child: MobileLibraryView(shell: shell),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  /// Takes the screen down and stops the source's timers.
  Future<void> finish(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    sources.dispose();
  }

  Future<void> addSource(WidgetTester tester) async {
    await tester.runAsync(
      () => sources.addNavidrome(
        name: "Navi",
        server: "http://navi.example",
        user: "u",
        password: "p",
      ),
    );
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(find.byKey(const ValueKey("source-picker")));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(
      find.byKey(ValueKey("source:${sources.remotes.single.id}")),
    );
    await tester.pump(const Duration(seconds: 1));
  }

  testWidgets("a source added while the library is shown is read at once", (
    tester,
  ) async {
    await pump(tester);
    await addSource(tester);
    expect(_Server.loads, 1);
  });

  testWidgets("a source being read says it is connecting", (tester) async {
    await pump(tester);
    await addSource(tester);
    expect(find.text(libraryText.mlSourceConnecting), findsOneWidget);
    // The status fills the pane, in place of its empty artists and tracks.
    expect(find.text("All Artists"), findsNothing);
    _Server.gate.complete();
    await tester.runAsync(pumpEventQueue);
    await tester.pumpAndSettle();
    expect(find.text(libraryText.mlSourceConnecting), findsNothing);
    expect(find.text("Anthem"), findsWidgets);
  });

  testWidgets("a source that failed says why", (tester) async {
    _Server.failWith = const SourceException("Server on fire");
    _Server.gate.complete();
    await pump(tester);
    await addSource(tester);
    await tester.runAsync(pumpEventQueue);
    await tester.pumpAndSettle();
    expect(find.text("Server on fire"), findsOneWidget);
    await finish(tester);
  });

  testWidgets("saving a source that failed reads it again at once", (
    tester,
  ) async {
    _Server.failWith = const SourceException("Server on fire");
    _Server.gate.complete();
    await pump(tester);
    await addSource(tester);
    await tester.runAsync(pumpEventQueue);
    await tester.pumpAndSettle();
    expect(find.text("Server on fire"), findsOneWidget);

    _Server.failWith = null;
    final id = sources.remotes.single.id;
    await tester.runAsync(() => sources.edit(id, password: "other"));
    await tester.runAsync(pumpEventQueue);
    await tester.pumpAndSettle();
    expect(_Server.loads, 2);
    expect(find.text("Server on fire"), findsNothing);
    expect(find.text("Anthem"), findsWidgets);
  });

  testWidgets("a source that can't be reached says so and can be tried again", (
    tester,
  ) async {
    sources.retryAfter = const Duration(hours: 1);
    _Server.failWith = const SourceException("No network");
    _Server.gate.complete();
    await pump(tester);
    await addSource(tester);
    await tester.runAsync(pumpEventQueue);
    await tester.pumpAndSettle();
    final name = sources.remotes.single.name;
    expect(find.text(libraryText.mlSourceOffline(name)), findsOneWidget);

    _Server.failWith = null;
    await tester.tap(find.text(libraryText.skinBrowserRetry));
    await tester.runAsync(pumpEventQueue);
    await tester.pumpAndSettle();
    expect(_Server.loads, 2);
    expect(find.text("Anthem"), findsWidgets);
    await finish(tester);
  });

  testWidgets("a source that failed is tried again, but not a refused login", (
    tester,
  ) async {
    sources.retryAfter = const Duration(milliseconds: 50);
    _Server.failWith = const SourceException("No network");
    _Server.gate.complete();
    await pump(tester);
    await addSource(tester);
    await tester.runAsync(pumpEventQueue);
    expect(_Server.loads, 1);

    _Server.failWith = null;
    await tester.pump(const Duration(milliseconds: 100));
    await tester.runAsync(pumpEventQueue);
    await tester.pumpAndSettle();
    expect(_Server.loads, 2);
    expect(find.text("Anthem"), findsWidgets);

    // A login the server refused is not retried: that needs a new password.
    _Server.failWith = const RemoteAuthException("Wrong password");
    await tester.runAsync(() => sources.reload(sources.remotes.single.id));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.runAsync(pumpEventQueue);
    expect(_Server.loads, 3);
    await finish(tester);
  });
}

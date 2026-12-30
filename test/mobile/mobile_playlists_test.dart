import "dart:io";

import "package:amped/src/mobile/mobile_files.dart";
import "package:amped/src/mobile/mobile_services.dart";
import "package:amped/src/mobile/mobile_shell.dart";
import "package:amped/src/player/audio_engine.dart";
import "package:amped/src/player/player_assembly.dart";
import "package:amped_core/amped_core.dart";
import "package:amped_l10n/amped_l10n.dart";
import "package:amped_library/amped_library.dart";
import "package:amped_playlist/amped_playlist.dart";
import "package:amped_skin/amped_skin.dart";
import "package:amped_skins/amped_skins.dart";
import "package:amped_storage/amped_storage.dart";
import "package:flutter/widgets.dart";
import "package:flutter_test/flutter_test.dart";

import "test_persistence.dart";

KeyValueStore settings = MemoryKeyValueStore();

class _Skins extends ChangeNotifier implements SkinManager {
  @override
  void followShades(bool Function(SkinWindow window) isShaded) {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Credentials extends Fake implements RemoteCredentialStore {}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory root;
  late MobileShell shell;

  setUp(() async {
    if (Injector.instance.isRegistered<KeyValueStore>()) {
      await Injector.instance.unregister<KeyValueStore>();
    }
    Injector.instance.registerSingleton<KeyValueStore>(MemoryKeyValueStore());
    settings = MemoryKeyValueStore();
    Playlist.soLoudPlaysSystemAudio = true;
    root = await Directory.systemTemp.createTemp("playlists");
    final cache = await SqliteTagCache.open("${root.path}/tags.sqlite");
    final phonePlayer = PlayerAssembly.create(
      store: MemoryKeyValueStore(),
      engine: AudioEngine(),
      playlist: Playlist()..tagCache = cache,
    );
    MobileServices.register(
      player: phonePlayer,
      sources: LibrarySourceManager(
        store: settings,
        local: MediaLibrary(),
        credentials: _Credentials(),
      ),
    );
    shell = MobileShell(
      player: phonePlayer,
      skins: _Skins(),
      localizations: await AppLocalizations.delegate.load(const Locale("en")),
      persistence: scratchPersistence(phonePlayer),
    )..supportFolder = () async => root.path;
    await shell.savedPlaylists.open(cache);
  });
  tearDown(() async {
    Playlist.soLoudPlaysSystemAudio = false;
    await root.delete(recursive: true);
  });

  Future<String> track(String name) async {
    final file = File("${root.path}/amped/Music/$name");
    await file.create(recursive: true);
    await file.writeAsString("x");
    return file.path;
  }

  List<String> listed() => [
    for (final entry in shell.player.playlist.entries) entry.location,
  ];

  test("a saved playlist is loaded back as it was, and stays saved", () async {
    final a = await track("a.mp3");
    final b = await track("b.m4a");
    await shell.player.playlist.add([a, b, "http://radio.example/"]);
    await shell.savePlaylistAs("Mine");
    shell.player.playlist.clear();

    await shell.loadPlaylist(shell.savedPlaylists.playlists.single);
    expect(listed(), [a, b, "http://radio.example/"]);

    // In a new run it is read from the database.
    final again = shell.savedPlaylists;
    await again.open(shell.player.playlist.tagCache!);
    expect(again.playlists.single.name, "Mine");
    expect(again.playlists.single.items, hasLength(3));
  });

  test("saving under a name again replaces that playlist", () async {
    await shell.player.playlist.add(["http://one.example/"]);
    await shell.savePlaylistAs("Mine");
    await shell.player.playlist.add(["http://two.example/"]);
    await shell.savePlaylistAs("Mine");
    expect(shell.savedPlaylists.playlists.single.items, hasLength(2));
  });

  test("paths from before iOS moved the app's folder still load", () async {
    final now = await track("a.mp3");
    const before = "/old/container/Library/amped/Music/a.mp3";
    expect(relocatedLocation(before, root.path), now);
    expect(relocatedLocation("http://x/", root.path), "http://x/");
    expect(
      relocatedLocation("/elsewhere/a.mp3", root.path),
      "/elsewhere/a.mp3",
    );
  });

  test("an imported file keeps what can be reached from here", () async {
    final here = await track("a.mp3");
    final list = File("${root.path}/in.m3u");
    await list.writeAsString(
      "#EXTM3U\n$here\n/gone/b.mp3\nhttp://radio.example/\n",
    );
    await shell.importPlaylist(list.path, "Road trip.m3u");
    expect(listed(), [here, "http://radio.example/"]);
    expect(shell.savedPlaylists.playlists.single.name, "Road trip");
  });
}

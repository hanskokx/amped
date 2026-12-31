import "dart:io";

import "package:amped/src/app/playlist_persistence.dart";
import "package:amped/src/mobile/device_bridge.dart";
import "package:amped/src/mobile/device_music.dart";
import "package:amped/src/mobile/mobile_services.dart";
import "package:amped/src/mobile/mobile_shell.dart";
import "package:amped/src/player/player_assembly.dart";
import "package:amped/src/player/player_state.dart";
import "package:amped/src/player/video_engine.dart";
import "package:amped_core/amped_core.dart";
import "package:amped_l10n/amped_l10n.dart";
import "package:amped_library/amped_library.dart";
import "package:amped_playlist/amped_playlist.dart";
import "package:amped_skins/amped_skins.dart";
import "package:amped_storage/amped_storage.dart";
import "package:amped_video_cast/amped_video_cast.dart";
import "package:flutter/services.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";

import "../shell_fakes.dart";

/// A real [MobileShell] with the real services, its settings in memory and
/// its files in a scratch folder.
class MobileHarness {
  MobileHarness._(this.shell, this.player, this.dir);

  final MobileShell shell;
  final PlayerState player;
  final Directory dir;

  static Future<MobileHarness> start({
    DeviceBridge? bridge,
    DeviceMusic? music,
    bool? airPlay,
    VideoCastController? cast,
    VideoEngine? video,
    LibrarySourceManager? sources,
  }) async {
    TestWidgetsFlutterBinding.ensureInitialized();
    final dir = Directory.systemTemp.createTempSync("mobile_harness");
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel("plugins.flutter.io/path_provider"),
          (call) async => dir.path,
        );
    await Injector.instance.reset();
    final store = MemoryKeyValueStore();
    Injector.instance.registerSingleton<KeyValueStore>(store);
    final cache = await SqliteTagCache.open("${dir.path}/tags.sqlite");
    final player = PlayerAssembly.create(
      store: store,
      engine: QuietEngine(),
      video: video,
      playlist: Playlist()..tagCache = cache,
    );
    MobileServices.register(player: player, sources: sources);
    final shell = MobileShell(
      player: player,
      skins: await SkinManager.load(store: store, classicOnly: true),
      localizations: await AppLocalizations.delegate.load(const Locale("en")),
      persistence: PlaylistPersistence.playlistOnly(
        playlist: player.playlist,
        store: store,
        directory: Directory("${dir.path}/amped"),
        openTagCache: () async => cache,
      ),
      bridge: bridge,
      music: music,
      airPlay: airPlay,
      cast: cast,
      // Station names that never ask the directory.
      stationNames: FakeStationNames(),
    );
    await shell.savedPlaylists.open(cache);
    return MobileHarness._(shell, player, dir);
  }

  Future<void> stop() async {
    shell.dispose();
    await Injector.instance.reset();
    // A background write (tags, covers) can land while it is deleted.
    for (var attempt = 0; attempt < 5; attempt++) {
      try {
        dir.deleteSync(recursive: true);
        break;
      } on FileSystemException {
        await Future<void>.delayed(const Duration(milliseconds: 100));
      }
    }
  }

  /// [child] with what the phone app's screens read from the context.
  Widget app(Widget child) => MaterialApp(
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    navigatorKey: shell.navigatorKey,
    scaffoldMessengerKey: shell.messengerKey,
    home: child,
  );
}

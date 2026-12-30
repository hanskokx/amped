import "dart:io";

import "package:amped/src/app/amped_shell.dart";
import "package:amped/src/app/desktop_services.dart";
import "package:amped/src/app/window_platform.dart";
import "package:amped/src/platform/single_instance.dart";
import "package:amped/src/player/audio_engine.dart";
import "package:amped/src/player/player_assembly.dart";
import "package:amped/src/player/player_state.dart";
import "package:amped_core/amped_core.dart";
import "package:amped_l10n/amped_l10n.dart";
import "package:amped_skins/amped_skins.dart";
import "package:amped_storage/amped_storage.dart";
import "package:flutter/services.dart";
import "package:flutter/widgets.dart";
import "package:flutter_test/flutter_test.dart";

import "fake_windows.dart";
import "shell_fakes.dart";

/// A real [AmpedShell] with its windows faked: made from the real services,
/// settings kept in memory and files in a scratch folder.
class ShellHarness {
  ShellHarness._(this.shell, this.host, this.player, this.dir);

  final AmpedShell shell;
  final FakeWindowHost host;
  final PlayerState player;
  final Directory dir;

  /// Starts the shell, with [unsavedPlaylist] as what a run that crashed left
  /// of its playlist.
  static Future<ShellHarness> start({
    String? unsavedPlaylist,
    LaunchRequest? launch,
    AudioEngine? engine,
    KeyValueStore? settings,
    FakeVideoEngine? video,
    String? skin,
    bool storeCopy = false,
    bool updatesOff = false,
  }) async {
    TestWidgetsFlutterBinding.ensureInitialized();
    final dir = Directory.systemTemp.createTempSync("shell_harness");
    if (unsavedPlaylist != null) {
      File("${dir.path}/amped/Amped.recovery.m3u8")
        ..createSync(recursive: true)
        ..writeAsStringSync(unsavedPlaylist);
    }
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel("plugins.flutter.io/path_provider"),
          (call) async => dir.path,
        );
    await Injector.instance.reset();
    final KeyValueStore store = settings ?? MemoryKeyValueStore();
    Injector.instance
      ..registerSingleton<KeyValueStore>(store)
      ..registerSingleton<AppDirectories>(
        AppDirectories(support: dir, temporary: dir),
      );
    // Which skin the shell starts with, otherwise the built-in default.
    if (skin != null) await store.setString(SkinManager.activeSkinKey, skin);
    if (updatesOff) await store.setString("amped.update_mode", "off");
    final host = FakeWindowHost();
    final player = PlayerAssembly.create(
      store: store,
      engine: engine ?? QuietEngine(),
      video: video,
    );
    final skins = await SkinManager.load(store: store);
    DesktopServices.register(player: player, skins: skins);
    final shell = await AmpedShell.load(
      player: player,
      skins: skins,
      localizations: lookupAppLocalizations(const Locale("en")),
      // A silent cast controller: building the menus must not open the
      // mDNS socket the real one looks for devices with.
      cast: SilentCast(),
      storeCopy: storeCopy,
      launch: launch,
      // Station names that never ask the directory.
      stationNames: FakeStationNames(),
      platform: WindowPlatform(
        nativeOf: host.nativeOf,
        createWindow: host.create,
        workAreas: host.areas,
        cursor: host.pointer,
        showMenu: host.showMenu,
      ),
    );
    // What the shell starts without waiting for (loading the visualizer)
    // settles before a test can end and take the shell down.
    await Future<void>.delayed(const Duration(milliseconds: 700));
    return ShellHarness._(shell, host, player, dir);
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
}

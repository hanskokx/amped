import "package:amped_core/amped_core.dart";
import "package:amped_storage/amped_storage.dart";

import "../classes/tray_mini_player_prefs.dart";
import "../classes/tray_mode.dart";

/// How the user wants the system tray, kept in the key-value store.
class SystemTrayApi {
  SystemTrayApi(this._store);

  final KeyValueStore _store;

  Future<Result<TrayMode, AppError>> readMode() async =>
      guard(() async => TrayMode.load(_store));

  Future<Result<TrayMiniPlayerPrefs, AppError>> readMiniPlayer() async =>
      guard(() async => TrayMiniPlayerPrefs.load(_store));

  Future<Result<void, AppError>> saveMode(TrayMode mode) =>
      guard(() => mode.save(_store));

  Future<Result<void, AppError>> saveMiniPlayer(TrayMiniPlayerPrefs prefs) =>
      guard(() => prefs.save(_store));
}

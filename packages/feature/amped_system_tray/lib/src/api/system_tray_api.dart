import "package:amped_core/amped_core.dart";
import "package:amped_storage/amped_storage.dart";

import "../classes/tray_mini_player_prefs.dart";
import "../classes/tray_mode.dart";

/// How the user wants the system tray, kept in the key-value store.
class SystemTrayApi {
  SystemTrayApi(this._store);

  final KeyValueStore _store;

  Future<Result<TrayMode, AppError>> readMode() async => Guard.run(
    () async => TrayMode.load(_store),
    module: "SystemTrayApi",
    method: "readMode",
  );

  Future<Result<TrayMiniPlayerPrefs, AppError>> readMiniPlayer() async =>
      Guard.run(
        () async => TrayMiniPlayerPrefs.load(_store),
        module: "SystemTrayApi",
        method: "readMiniPlayer",
      );

  Future<Result<void, AppError>> saveMode(TrayMode mode) => Guard.run(
    () => mode.save(_store),
    module: "SystemTrayApi",
    method: "saveMode",
  );

  Future<Result<void, AppError>> saveMiniPlayer(TrayMiniPlayerPrefs prefs) =>
      Guard.run(
        () => prefs.save(_store),
        module: "SystemTrayApi",
        method: "saveMiniPlayer",
      );
}

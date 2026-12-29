import "package:amped_storage/amped_storage.dart";
import "package:flutter/foundation.dart";

/// Which skins a backup takes along. Both start on.
class BackupSettings extends ChangeNotifier {
  BackupSettings(this._store);

  static const String allSkinsKey = "amped.backup_all_skins";
  static const String currentSkinKey = "amped.backup_current_skin";

  final KeyValueStore _store;

  /// Every installed skin goes into a backup.
  bool get allSkins => _store.getBool(allSkinsKey) ?? true;

  /// The skin that is on goes into a backup, when not all of them do.
  bool get currentSkin => _store.getBool(currentSkinKey) ?? true;

  Future<void> setAllSkins({required bool value}) => _set(allSkinsKey, value);

  Future<void> setCurrentSkin({required bool value}) =>
      _set(currentSkinKey, value);

  Future<void> _set(String key, bool value) async {
    await _store.setBool(key, value);
    notifyListeners();
  }
}

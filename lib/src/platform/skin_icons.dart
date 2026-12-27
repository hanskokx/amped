import "package:amped_logging/amped_logging.dart";
import "package:amped_storage/amped_storage.dart";
import "package:flutter/foundation.dart";

import "file_types.dart";

/// Whether the file manager shows skin files as pictures of the skins.
class SkinIcons extends ChangeNotifier {
  SkinIcons(this._store, {this.apply = applySkinIcons});

  final KeyValueStore _store;

  /// Tells the system what was chosen.
  final Future<void> Function(bool enabled) apply;

  bool get enabled => _store.getBool(skinIconsKey) ?? true;

  Future<void> setEnabled(bool enabled) async {
    final saved = _store.setBool(skinIconsKey, enabled);
    notifyListeners();
    await saved;
    try {
      await apply(enabled);
    } on Object catch (error) {
      Arcane.log(
        "Could not change the skin icons",
        metadata: {"error": "$error"},
        level: Level.warning,
        module: "SkinIcons",
      );
    }
  }
}

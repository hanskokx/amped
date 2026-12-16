import "package:amped_skin/amped_skin.dart";
import "package:amped_storage/amped_storage.dart";

import "skin_manager.dart";

/// The saved choice of skin in earlier releases.
class SkinMigrations implements SettingsMigrations {
  const SkinMigrations();

  /// What the built-in base skin was called before it became [baseSkinName].
  static const _formerBaseSkinName = "Base";

  @override
  String get id => "skins";

  @override
  List<SettingsMigration> get migrations => const [
    SettingsMigration(
      version: 1,
      name: "rename the saved base skin",
      run: renameBaseSkin,
    ),
  ];

  /// A saved choice of the base skin under its former name now names it
  /// [baseSkinName], which is how the registry knows it.
  static Future<void> renameBaseSkin(KeyValueStore store) async {
    if (store.getString(SkinManager.activeSkinKey) != _formerBaseSkinName)
      return;
    await store.setString(SkinManager.activeSkinKey, baseSkinName);
  }
}

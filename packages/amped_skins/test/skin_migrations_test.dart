import "package:amped_skin/amped_skin.dart";
import "package:amped_skins/amped_skins.dart";
import "package:amped_storage/amped_storage.dart";
import "package:flutter_test/flutter_test.dart";

void main() {
  test(
    "a saved choice of the base skin under its former name is renamed",
    () async {
      final store = MemoryKeyValueStore({
        SkinManager.activeSkinKey: "Base",
        "other": 1,
      });

      await SkinMigrations.renameBaseSkin(store);

      expect(store.getString(SkinManager.activeSkinKey), baseSkinName);
    },
  );

  test("another skin, or none, is left as it is", () async {
    final store = MemoryKeyValueStore({SkinManager.activeSkinKey: "Neon"});
    await SkinMigrations.renameBaseSkin(store);
    expect(store.getString(SkinManager.activeSkinKey), "Neon");

    final empty = MemoryKeyValueStore();
    await SkinMigrations.renameBaseSkin(empty);
    expect(empty.containsKey(SkinManager.activeSkinKey), isFalse);
  });

  test("the step is due once, and the migrator accepts it", () async {
    final store = MemoryKeyValueStore({SkinManager.activeSkinKey: "Base"});

    final result = await SettingsMigrator(const [SkinMigrations()]).run(store);

    expect(result.succeeded, isTrue);
    expect(store.getString(SkinManager.activeSkinKey), baseSkinName);
  });
}

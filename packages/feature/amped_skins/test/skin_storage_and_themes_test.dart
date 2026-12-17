import "package:amped_skins/src/classes/store_skin_storage.dart";
import "package:amped_skins/src/services/skin_color_themes.dart";
import "package:amped_storage/amped_storage.dart";
import "package:amped_wasabi/amped_wasabi.dart";
import "package:flutter_test/flutter_test.dart";

/// A store that cannot be read, as a broken disk would be.
class _Broken extends MemoryKeyValueStore {
  @override
  String? getString(String key) => throw StateError("unreadable");

  @override
  Future<bool> setString(String key, String value) =>
      throw StateError("unwritable");
}

void main() {
  test("a skin's settings are kept in the app's store", () async {
    final store = MemoryKeyValueStore();
    final storage = StoreSkinStorage(store);
    storage
      ..setBool("flag", value: true)
      ..setString("name", "Mine")
      ..setStringList("list", ["a", "b"]);
    await Future<void>.delayed(Duration.zero);
    expect(storage.getBool("flag"), isTrue);
    expect(storage.getString("name"), "Mine");
    expect(storage.getStringList("list"), ["a", "b"]);
    expect(storage.keys, containsAll(["flag", "name", "list"]));
    storage.remove("name");
    await Future<void>.delayed(Duration.zero);
    expect(storage.getString("name"), isNull);
    expect(storage.keys, isNot(contains("name")));
  });

  group("color themes", () {
    test("a theme and the user's own are kept per skin", () async {
      final themes = SkinColorThemes(MemoryKeyValueStore());
      expect(await themes.savedTheme("Skin"), isNull);
      expect(await themes.savedCustomThemes("Skin"), isEmpty);
      await themes.persist(
        "Skin",
        theme: "Dusk",
        customs: [WasabiGammaSet("Mine", custom: true)],
      );
      expect(await themes.savedTheme("Skin"), "Dusk");
      // Shared by default, so another skin comes back to it too.
      expect(await themes.savedTheme("Other"), "Dusk");
      final customs = await themes.savedCustomThemes("Skin");
      expect(customs.single.name, "Mine");
      expect(customs.single.custom, isTrue);
      expect(await themes.savedCustomThemes("Other"), isEmpty);
    });

    test("a theme kept alone for a skin when sharing is off", () async {
      final store = MemoryKeyValueStore();
      final themes = SkinColorThemes(store);
      await themes.persist("Skin", theme: "Dusk", customs: const []);
      await store.setString(
        SkinColorThemes.themeKey(wasabiShareColorThemeKey),
        "0",
      );
      expect(await themes.savedTheme("Skin"), "Dusk");
      expect(await themes.savedTheme("Other"), isNull);
    });

    test("no theme leaves what was saved before", () async {
      final themes = SkinColorThemes(MemoryKeyValueStore());
      await themes.persist("Skin", theme: "Dusk", customs: const []);
      await themes.persist("Skin", theme: null, customs: const []);
      expect(await themes.savedTheme("Skin"), "Dusk");
    });

    test("garbage in the store is no custom theme", () async {
      final store = MemoryKeyValueStore();
      await store.setString("amped.custom_color_themes.Skin", "{not json");
      expect(await SkinColorThemes(store).savedCustomThemes("Skin"), isEmpty);
      await store.setString("amped.custom_color_themes.Skin", '{"a":1}');
      expect(await SkinColorThemes(store).savedCustomThemes("Skin"), isEmpty);
    });

    test("a store that fails costs nothing but the setting", () async {
      final themes = SkinColorThemes(_Broken());
      expect(await themes.savedTheme("Skin"), isNull);
      expect(await themes.savedCustomThemes("Skin"), isEmpty);
      await themes.persist("Skin", theme: "Dusk", customs: const []);
    });
  });
}

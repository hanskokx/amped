import "package:amped_storage/amped_storage.dart";
import "package:flutter_test/flutter_test.dart";
import "package:shared_preferences/shared_preferences.dart";

void main() {
  test("getValue returns each kind as saved", () async {
    SharedPreferences.setMockInitialValues({
      "b": true,
      "i": 2,
      "d": 1.5,
      "s": "x",
      "l": ["a", "b"],
    });
    final KeyValueStore saved = await SharedPreferencesStore.open();
    final KeyValueStore memory = MemoryKeyValueStore({
      "b": true,
      "i": 2,
      "d": 1.5,
      "s": "x",
      "l": ["a", "b"],
    });

    for (final store in [saved, memory]) {
      expect(store.getValue("b"), isTrue);
      expect(store.getValue("i"), 2);
      expect(store.getValue("d"), 1.5);
      expect(store.getValue("s"), "x");
      expect(store.getValue("l"), isA<List<String>>());
      expect(store.getValue("l"), ["a", "b"]);
      expect(store.getValue("missing"), isNull);
    }
  });

  group("SharedPreferencesStore", () {
    test("reads what was saved before it opened", () async {
      SharedPreferences.setMockInitialValues({"a": true, "b": 2, "c": "x"});

      final KeyValueStore store = await SharedPreferencesStore.open();

      expect(store.getBool("a"), isTrue);
      expect(store.getInt("b"), 2);
      expect(store.getString("c"), "x");
      expect(store.getString("missing"), isNull);
    });

    test("writes show up in the next read and in the keys", () async {
      SharedPreferences.setMockInitialValues({});
      final KeyValueStore store = await SharedPreferencesStore.open();

      await store.setDouble("d", 1.5);
      await store.setStringList("list", ["one", "two"]);

      expect(store.getDouble("d"), 1.5);
      expect(store.getStringList("list"), ["one", "two"]);
      expect(store.keys, {"d", "list"});
      expect(store.containsKey("d"), isTrue);
    });

    test("remove forgets a value", () async {
      SharedPreferences.setMockInitialValues({"a": 1});
      final KeyValueStore store = await SharedPreferencesStore.open();

      await store.remove("a");

      expect(store.containsKey("a"), isFalse);
    });

    test("shares its values with SharedPreferences itself", () async {
      SharedPreferences.setMockInitialValues({});
      final KeyValueStore store = await SharedPreferencesStore.open();

      await store.setBool("flag", true);

      final SharedPreferences direct = await SharedPreferences.getInstance();
      expect(direct.getBool("flag"), isTrue);
    });

    test("reload keeps what is saved", () async {
      SharedPreferences.setMockInitialValues({"a": "kept"});
      final KeyValueStore store = await SharedPreferencesStore.open();

      await store.reload();

      expect(store.getString("a"), "kept");
    });
  });

  group("MemoryKeyValueStore", () {
    test("reload changes nothing", () async {
      final KeyValueStore store = MemoryKeyValueStore({"a": 1});

      await store.reload();

      expect(store.getInt("a"), 1);
    });
    test("starts with its initial values", () {
      final KeyValueStore store = MemoryKeyValueStore({"a": true, "n": 3});

      expect(store.getBool("a"), isTrue);
      expect(store.getInt("n"), 3);
    });

    test("answers null for a value of another type", () {
      final KeyValueStore store = MemoryKeyValueStore({"a": "text"});

      expect(store.getBool("a"), isNull);
      expect(store.getString("a"), "text");
    });

    test("keeps a copy of a list it was given", () async {
      final KeyValueStore store = MemoryKeyValueStore();
      final List<String> list = ["a"];

      await store.setStringList("list", list);
      list.add("b");

      expect(store.getStringList("list"), ["a"]);
    });

    test("remove forgets a value", () async {
      final KeyValueStore store = MemoryKeyValueStore({"a": 1});

      await store.remove("a");

      expect(store.keys, isEmpty);
    });
  });
}

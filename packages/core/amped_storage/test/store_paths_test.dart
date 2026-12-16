import "package:amped_storage/amped_storage.dart";
import "package:flutter/services.dart";
import "package:flutter_secure_storage/flutter_secure_storage.dart";
import "package:flutter_test/flutter_test.dart";
import "package:shared_preferences/shared_preferences.dart";

class _Failing extends FlutterSecureStorage {
  _Failing(this.code, {this.failRead = true, this.failDelete = true});

  final String code;
  final bool failRead;
  final bool failDelete;

  @override
  Future<String?> read({
    required String key,
    AppleOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    AppleOptions? mOptions,
    WindowsOptions? wOptions,
  }) async {
    if (failRead) throw PlatformException(code: code);
    return null;
  }

  @override
  Future<void> delete({
    required String key,
    AppleOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    AppleOptions? mOptions,
    WindowsOptions? wOptions,
  }) async {
    if (failDelete) throw PlatformException(code: code);
  }
}

void main() {
  test("the memory store keeps every type and forgets a key", () async {
    final store = MemoryKeyValueStore({"a": 1});
    await store.setBool("b", true);
    await store.setInt("i", 2);
    await store.setDouble("d", 1.5);
    await store.setString("s", "x");
    final list = ["p"];
    await store.setStringList("l", list);
    list.add("q");
    expect(store.getBool("b"), isTrue);
    expect(store.getInt("i"), 2);
    expect(store.getDouble("d"), 1.5);
    expect(store.getString("s"), "x");
    expect(store.getStringList("l"), ["p"]);
    expect(store.getString("b"), isNull);
    expect(store.keys, {"a", "b", "i", "d", "s", "l"});
    await store.remove("b");
    expect(store.containsKey("b"), isFalse);
    await store.reload();
  });

  test(
    "the shared preferences store removes, reloads and reads doubles",
    () async {
      SharedPreferences.setMockInitialValues({
        "d": 2.5,
        "l": ["a"],
      });
      final store = await SharedPreferencesStore.open();
      expect(store.getDouble("d"), 2.5);
      expect(store.getStringList("l"), ["a"]);
      await store.setBool("b", true);
      await store.setInt("i", 3);
      await store.setString("s", "t");
      await store.remove("b");
      expect(store.getBool("b"), isNull);
      await store.reload();
      expect(store.getInt("i"), 3);
      expect(store.getString("s"), "t");
    },
  );

  test("a read error from the primary keychain reaches the caller", () {
    final store = SystemSecureStore(
      storage: _Failing("other"),
      fallback: _Failing("other"),
    );
    expect(store.read("k"), throwsA(isA<PlatformException>()));
  });

  test("a failing fallback read counts as not found", () async {
    final store = SystemSecureStore(
      storage: _Failing("x", failRead: false),
      fallback: _Failing("x"),
    );
    expect(await store.read("k"), isNull);
  });

  test("delete reports the primary's error after trying the fallback", () {
    final store = SystemSecureStore(
      storage: _Failing("primary"),
      fallback: _Failing("fallback"),
    );
    expect(
      store.delete("k"),
      throwsA(
        isA<PlatformException>().having((e) => e.code, "code", "primary"),
      ),
    );
  });

  test("delete reports the fallback's error when only it fails", () {
    final store = SystemSecureStore(
      storage: _Failing("x", failDelete: false),
      fallback: _Failing("fallback"),
    );
    expect(
      store.delete("k"),
      throwsA(
        isA<PlatformException>().having((e) => e.code, "code", "fallback"),
      ),
    );
  });

  test(
    "delete switches to the fallback when the entitlement is missing",
    () async {
      final store = SystemSecureStore(
        storage: _Failing(SystemSecureStore.missingEntitlement),
        fallback: _Failing("x", failRead: false, failDelete: false),
      );
      await store.delete("k");
      // Later reads use the fallback alone.
      expect(await store.read("k"), isNull);
    },
  );

  test("a store with no fallback rethrows a delete error", () {
    final store = SystemSecureStore(storage: _Failing("other"));
    expect(store.delete("k"), throwsA(isA<PlatformException>()));
  });
}

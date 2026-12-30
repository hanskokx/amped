import "package:amped_core/amped_core.dart";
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
  int deletes = 0;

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
    deletes++;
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

  SystemSecureStore over(
    FlutterSecureStorage storage, [
    FlutterSecureStorage? fallback,
  ]) => SystemSecureStore(
    platform: HostPlatform.macos,
    storage: storage,
    fallback: fallback,
  );

  test("a read error from either keychain reaches the caller", () async {
    final primary = over(_Failing("primary"), _Failing("fallback"));
    final fallback = over(_Failing("x", failRead: false), _Failing("fallback"));

    expect((await primary.read("k")).error.message, contains("primary"));
    expect((await fallback.read("k")).error.message, contains("fallback"));
  });

  test(
    "delete removes from both stores and reports the first failure",
    () async {
      final fallback = _Failing("fallback");
      final both = await over(_Failing("primary"), fallback).delete("k");
      expect(both.error.message, contains("primary"));
      expect(fallback.deletes, 1);

      final second = await over(
        _Failing("x", failDelete: false),
        _Failing("fallback"),
      ).delete("k");
      expect(second.error.message, contains("fallback"));
    },
  );

  test(
    "delete switches to the fallback when the entitlement is missing",
    () async {
      final store = over(
        _Failing(SystemSecureStore.missingEntitlement),
        _Failing("x", failRead: false, failDelete: false),
      );
      expect((await store.delete("k")).isSuccess, isTrue);
      // Later reads use the fallback alone.
      expect((await store.read("k")).value, isNull);
    },
  );

  test("a store with no fallback reports a delete error", () async {
    expect((await over(_Failing("other")).delete("k")).isFailure, isTrue);
  });
}

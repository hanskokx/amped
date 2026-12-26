import "dart:convert";

import "package:amped_storage/amped_storage.dart";
import "package:flutter/foundation.dart";
import "package:flutter/services.dart";
import "package:flutter_secure_storage/flutter_secure_storage.dart";
import "package:flutter_test/flutter_test.dart";

void main() {
  group("MemorySecureStore", () {
    test("writes, reads and deletes", () async {
      final SecureStore store = MemorySecureStore();

      await store.write("k", "secret");
      expect(await store.read("k"), "secret");

      await store.delete("k");
      expect(await store.read("k"), isNull);
    });

    test("starts with its initial values", () async {
      final SecureStore store = MemorySecureStore({"k": "v"});

      expect(await store.read("k"), "v");
    });
  });

  group("SystemSecureStore", () {
    test("passes reads and writes to the system storage", () async {
      FlutterSecureStorage.setMockInitialValues({"k": "saved"});
      final SecureStore store = SystemSecureStore(
        storage: const FlutterSecureStorage(),
      );

      expect(await store.read("k"), "saved");

      await store.write("k", "changed");
      expect(await store.read("k"), "changed");

      await store.delete("k");
      expect(await store.read("k"), isNull);
    });

    for (final secret in [
      '{"user":"ann","password":"p@ss"}',
      r"back\slash",
      "two\nlines",
    ]) {
      // GNOME Keyring loses a secret with a backslash in it when its keyring
      // has no password. The plugin keeps every secret in one JSON text, which
      // writes a quote, a backslash or a line break with one.
      test(
        "keeps ${jsonEncode(secret)} without backslashes on Linux",
        () async {
          debugDefaultTargetPlatformOverride = TargetPlatform.linux;
          addTearDown(() => debugDefaultTargetPlatformOverride = null);
          final storage = _MemoryFlutterSecureStorage();
          final store = SystemSecureStore(storage: storage);

          await store.write("k", secret);

          final kept = await storage.read(key: "k");
          expect(jsonEncode({"k": kept}), isNot(contains(r"\")));
          expect(await store.read("k"), secret);
        },
      );
    }

    test("reads a secret Linux kept as it was", () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.linux;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);
      final store = SystemSecureStore(
        storage: _MemoryFlutterSecureStorage({"k": '{"user":"ann"}'}),
      );

      expect(await store.read("k"), '{"user":"ann"}');
    });

    test("keeps secrets as they are on other systems", () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.windows;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);
      final storage = _MemoryFlutterSecureStorage();

      await SystemSecureStore(storage: storage).write("k", '{"user":"ann"}');

      expect(await storage.read(key: "k"), '{"user":"ann"}');
    });

    test("falls back when the keychain group is missing", () async {
      FlutterSecureStorage.setMockInitialValues({});
      final store = SystemSecureStore(
        storage: _Refusing(),
        fallback: const FlutterSecureStorage(),
      );

      await store.write("k", "v");
      expect(await store.read("k"), "v");
    });

    test(
      "falls back when the missing entitlement is reported in details",
      () async {
        FlutterSecureStorage.setMockInitialValues({});
        final store = SystemSecureStore(
          storage: _Refusing(
            code: "Unexpected security result code",
            message: "A required entitlement isn't present.",
            details: -34018,
          ),
          fallback: const FlutterSecureStorage(),
        );

        await store.write("k", "v");
        expect(await store.read("k"), "v");
      },
    );

    test(
      "reads a login-keychain value when the data protection keychain is empty",
      () async {
        final fallback = _MemoryFlutterSecureStorage({"k": "saved"});
        final store = SystemSecureStore(
          storage: _MemoryFlutterSecureStorage(),
          fallback: fallback,
        );

        expect(await store.read("k"), "saved");
      },
    );

    test("deletes from both keychains", () async {
      final primary = _MemoryFlutterSecureStorage({"k": "old"});
      final fallback = _MemoryFlutterSecureStorage({"k": "old"});
      final store = SystemSecureStore(storage: primary, fallback: fallback);

      await store.delete("k");

      expect(await primary.read(key: "k"), isNull);
      expect(await fallback.read(key: "k"), isNull);
    });

    test("rethrows other errors", () async {
      final store = SystemSecureStore(
        storage: _Refusing(code: "other"),
        fallback: const FlutterSecureStorage(),
      );

      expect(store.read("k"), throwsA(isA<PlatformException>()));
    });
  });
}

class _Refusing extends FlutterSecureStorage {
  _Refusing({
    this.code = SystemSecureStore.missingEntitlement,
    this.message,
    this.details,
  });

  final String code;
  final String? message;
  final Object? details;

  PlatformException get _error =>
      PlatformException(code: code, message: message, details: details);

  @override
  Future<String?> read({
    required String key,
    AppleOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    AppleOptions? mOptions,
    WindowsOptions? wOptions,
  }) => throw _error;

  @override
  Future<void> write({
    required String key,
    required String? value,
    AppleOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    AppleOptions? mOptions,
    WindowsOptions? wOptions,
  }) => throw _error;

  @override
  Future<void> delete({
    required String key,
    AppleOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    AppleOptions? mOptions,
    WindowsOptions? wOptions,
  }) => throw _error;
}

class _MemoryFlutterSecureStorage extends FlutterSecureStorage {
  _MemoryFlutterSecureStorage([Map<String, String> initial = const {}])
    : _values = {...initial};

  final Map<String, String> _values;

  @override
  Future<String?> read({
    required String key,
    AppleOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    AppleOptions? mOptions,
    WindowsOptions? wOptions,
  }) async => _values[key];

  @override
  Future<void> write({
    required String key,
    required String? value,
    AppleOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    AppleOptions? mOptions,
    WindowsOptions? wOptions,
  }) async {
    if (value == null) {
      _values.remove(key);
    } else {
      _values[key] = value;
    }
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
    _values.remove(key);
  }
}

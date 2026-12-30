import "dart:convert";

import "package:amped_core/amped_core.dart";
import "package:amped_logging/amped_logging.dart";
import "package:amped_storage/amped_storage.dart";
import "package:flutter/services.dart";
import "package:flutter_secure_storage/flutter_secure_storage.dart";
import "package:flutter_test/flutter_test.dart";

void main() {
  group("MemorySecureStore", () {
    test("writes, reads and deletes", () async {
      final SecureStore store = MemorySecureStore();

      expect((await store.write("k", "secret")).isSuccess, isTrue);
      expect((await store.read("k")).value, "secret");

      expect((await store.delete("k")).isSuccess, isTrue);
      expect((await store.read("k")).value, isNull);
    });

    test("starts with its initial values", () async {
      final SecureStore store = MemorySecureStore({"k": "v"});

      expect((await store.read("k")).value, "v");
    });
  });

  group("SystemSecureStore", () {
    test("passes reads and writes to the system storage", () async {
      FlutterSecureStorage.setMockInitialValues({"k": "saved"});
      final SecureStore store = _store(
        const FlutterSecureStorage(),
      );

      expect((await store.read("k")).value, "saved");

      expect((await store.write("k", "changed")).isSuccess, isTrue);
      expect((await store.read("k")).value, "changed");

      expect((await store.delete("k")).isSuccess, isTrue);
      expect((await store.read("k")).value, isNull);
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
          final storage = _MemoryFlutterSecureStorage();
          final store = _store(storage, platform: HostPlatform.linux);

          expect((await store.write("k", secret)).isSuccess, isTrue);

          final kept = await storage.read(key: "k");
          expect(jsonEncode({"k": kept}), isNot(contains(r"\")));
          expect((await store.read("k")).value, secret);
        },
      );
    }

    test("reads a secret Linux kept as it was", () async {
      final store = _store(
        _MemoryFlutterSecureStorage({"k": '{"user":"ann"}'}),
        platform: HostPlatform.linux,
      );

      expect((await store.read("k")).value, '{"user":"ann"}');
    });

    test("keeps secrets as they are on other systems", () async {
      final storage = _MemoryFlutterSecureStorage();

      await _store(
        storage,
        platform: HostPlatform.windows,
      ).write("k", '{"user":"ann"}');

      expect(await storage.read(key: "k"), '{"user":"ann"}');
    });

    test("falls back when the keychain group is missing", () async {
      FlutterSecureStorage.setMockInitialValues({});
      final store = _store(
        _Refusing(),
        fallback: const FlutterSecureStorage(),
      );

      expect((await store.write("k", "v")).isSuccess, isTrue);
      expect((await store.read("k")).value, "v");
    });

    test(
      "falls back when the missing entitlement is reported in details",
      () async {
        FlutterSecureStorage.setMockInitialValues({});
        final store = _store(
          _Refusing(
            code: "Unexpected security result code",
            message: "A required entitlement isn't present.",
            details: -34018,
          ),
          fallback: const FlutterSecureStorage(),
        );

        expect((await store.write("k", "v")).isSuccess, isTrue);
        expect((await store.read("k")).value, "v");
      },
    );

    test(
      "reads a login-keychain value when the data protection keychain is empty",
      () async {
        final fallback = _MemoryFlutterSecureStorage({"k": "saved"});
        final store = _store(
          _MemoryFlutterSecureStorage(),
          fallback: fallback,
        );

        expect((await store.read("k")).value, "saved");
      },
    );

    test("deletes from both keychains", () async {
      final primary = _MemoryFlutterSecureStorage({"k": "old"});
      final fallback = _MemoryFlutterSecureStorage({"k": "old"});
      final store = _store(primary, fallback: fallback);

      expect((await store.delete("k")).isSuccess, isTrue);

      expect(await primary.read(key: "k"), isNull);
      expect(await fallback.read(key: "k"), isNull);
    });

    group("when the storage fails", () {
      late MemoryInterface log;

      setUp(() async {
        Arcane.logger.reset();
        log = MemoryInterface(now: DateTime.now);
        await Arcane.logger.registerInterface(log);
        addTearDown(Arcane.logger.reset);
      });

      test("a locked keyring is an Error, not a missing secret", () async {
        final locked = _Refusing(code: "KeyringLocked");
        final alone = _store(locked);
        final behindAnEmptyOne = _store(
          _MemoryFlutterSecureStorage(),
          fallback: locked,
        );

        expect((await alone.read("k")).isFailure, isTrue);
        expect((await alone.write("k", "v")).isFailure, isTrue);
        expect((await alone.delete("k")).isFailure, isTrue);
        expect((await behindAnEmptyOne.read("k")).isFailure, isTrue);
        expect(log.text, contains("KeyringLocked"));
      });

      test("a failed write leaves the login keychain's secret", () async {
        final fallback = _MemoryFlutterSecureStorage({"k": "saved"});
        final store = _store(_Refusing(code: "other"), fallback: fallback);

        expect((await store.write("k", "new")).isFailure, isTrue);
        expect(await fallback.read(key: "k"), "saved");
      });

      for (final kept in ["amped:base64:hunter2!", "amped:base64:/w=="]) {
        test("a kept value that is not base64 is an Error ($kept)", () async {
          final storage = _MemoryFlutterSecureStorage({"k": kept});

          final result = await _store(storage).read("k");

          expect(result.isFailure, isTrue);
          expect(result.error.cause, isA<FormatException>());
          expect(
            "${result.error.message} ${result.error.cause}",
            isNot(contains("hunter2")),
          );
          expect(log.text, contains("A saved secret is damaged"));
          expect(log.text, isNot(contains("hunter2")));
          expect(await storage.read(key: "k"), kept);
        });
      }

      test("what the system says is neither logged nor returned", () async {
        final store = _store(
          _Refusing(
            code: "StorageError",
            message: 'parse error; last read: "hunter2"',
            details: "at hunter2",
          ),
        );

        final errors = [
          (await store.read("k")).error,
          (await store.write("k", "hunter2")).error,
          (await store.delete("k")).error,
        ];

        for (final error in errors) {
          expect("${error.message} ${error.cause}", isNot(contains("hunter2")));
        }
        expect(log.text, contains("StorageError"));
        expect(log.text, isNot(contains("hunter2")));
      });

      test("a status number the system gives is logged", () async {
        await _store(_Refusing(code: "other", details: -25308)).read("k");

        expect(log.text, contains("-25308"));
      });
    });
  });
}

SystemSecureStore _store(
  FlutterSecureStorage storage, {
  FlutterSecureStorage? fallback,
  HostPlatform platform = HostPlatform.macos,
}) => SystemSecureStore(
  platform: platform,
  storage: storage,
  fallback: fallback,
);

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

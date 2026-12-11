import "package:flutter_secure_storage/flutter_secure_storage.dart";

/// Where secrets are kept: passwords and tokens by name.
///
/// Reading, writing and deleting can throw when the system's storage is
/// unavailable; whoever uses a store decides what that means.
abstract interface class SecureStore {
  /// The secret saved under [key], or null.
  Future<String?> read(String key);

  Future<void> write(String key, String value);

  /// Forgets [key].
  Future<void> delete(String key);
}

/// Secrets in the system's secure storage: the Keychain on macOS and iOS, the
/// Credential Manager on Windows, the Secret Service (libsecret) on Linux.
class SystemSecureStore implements SecureStore {
  /// A store over the system's, or over [storage] when a test gives one.
  SystemSecureStore({FlutterSecureStorage? storage})
    : _storage =
          storage ??
          const FlutterSecureStorage(
            // Readable after the first unlock, so a refresh the system runs
            // in the background, with the phone locked, can still sign in.
            iOptions: IOSOptions(
              accessibility: KeychainAccessibility.first_unlock,
            ),
            // The app isn't sandboxed, so it uses the login keychain
            // rather than one that needs a signed keychain group.
            mOptions: MacOsOptions(usesDataProtectionKeychain: true),
          );

  final FlutterSecureStorage _storage;

  @override
  Future<String?> read(String key) => _storage.read(key: key);

  @override
  Future<void> write(String key, String value) =>
      _storage.write(key: key, value: value);

  @override
  Future<void> delete(String key) => _storage.delete(key: key);
}

/// Secrets held in memory, for tests and previews.
class MemorySecureStore implements SecureStore {
  /// A store that starts with [initial].
  MemorySecureStore([Map<String, String> initial = const {}])
    : _values = {...initial};

  final Map<String, String> _values;

  @override
  Future<String?> read(String key) async => _values[key];

  @override
  Future<void> write(String key, String value) async => _values[key] = value;

  @override
  Future<void> delete(String key) async => _values.remove(key);
}

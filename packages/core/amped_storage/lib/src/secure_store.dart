import "dart:convert";

import "package:flutter/foundation.dart";
import "package:flutter/services.dart";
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
  ///
  /// On macOS it prefers the Data Protection keychain, which doesn't ask for
  /// the login password on every launch. That keychain needs the
  /// `keychain-access-groups` entitlement, which an ad hoc signed build can't
  /// carry, so when the system refuses it ([missingEntitlement]) the store
  /// falls back to the login keychain for good.
  SystemSecureStore({
    FlutterSecureStorage? storage,
    FlutterSecureStorage? fallback,
  }) : _primary = storage ?? _dataProtection,
       _fallback = storage == null ? (fallback ?? _login) : fallback;

  /// The Keychain's "entitlement missing" status, as the system reports it.
  /// The Flutter plugin surfaces it as `details` (and sometimes in the
  /// message) of an "Unexpected security result code" PlatformException.
  static const missingEntitlement = "-34018";

  static bool _isMissingEntitlement(PlatformException error) {
    if (error.code == missingEntitlement) return true;
    if (error.message?.contains(missingEntitlement) ?? false) return true;
    final details = error.details;
    return details != null && details.toString().contains(missingEntitlement);
  }

  // Readable after the first unlock, so a refresh the system runs in the
  // background, with the phone locked, can still sign in.
  static const _ios = IOSOptions(
    accessibility: KeychainAccessibility.first_unlock,
  );

  static const _dataProtection = FlutterSecureStorage(
    iOptions: _ios,
    mOptions: MacOsOptions(usesDataProtectionKeychain: true),
  );

  static const _login = FlutterSecureStorage(
    iOptions: _ios,
    mOptions: MacOsOptions(usesDataProtectionKeychain: false),
  );

  final FlutterSecureStorage _primary;
  final FlutterSecureStorage? _fallback;
  bool _useFallback = false;

  FlutterSecureStorage get _current =>
      _useFallback ? _fallback ?? _primary : _primary;

  Future<T> _run<T>(
    Future<T> Function(FlutterSecureStorage storage) action,
  ) async {
    try {
      return await action(_current);
    } on PlatformException catch (error) {
      final fallback = _fallback;
      if (_useFallback || fallback == null || !_isMissingEntitlement(error)) {
        rethrow;
      }
      _useFallback = true;
      return action(fallback);
    }
  }

  /// Marks a secret kept as base64.
  static const _encoded = "amped:base64:";

  // The Linux plugin keeps every secret in one JSON text, and GNOME Keyring
  // loses a secret with a backslash in it when the keyring has no password, as
  // one set to unlock by itself has none. Base64 gives JSON nothing to escape.
  static String _toKeep(String value) =>
      defaultTargetPlatform == TargetPlatform.linux
      ? "$_encoded${base64Encode(utf8.encode(value))}"
      : value;

  static String? _fromKept(String? value) =>
      value != null && value.startsWith(_encoded)
      ? utf8.decode(base64Decode(value.substring(_encoded.length)))
      : value;

  @override
  Future<String?> read(String key) async => _fromKept(await _read(key));

  Future<String?> _read(String key) async {
    try {
      final value = await _run((s) => s.read(key: key));
      if (value != null) return value;
    } on PlatformException {
      // _run already fell back for a missing-entitlement primary. Any other
      // error is surfaced to the caller, matching the previous behavior.
      rethrow;
    }
    final fallback = _fallback;
    if (_useFallback || fallback == null) return null;
    try {
      return await fallback.read(key: key);
    } on PlatformException {
      return null;
    }
  }

  @override
  Future<void> write(String key, String value) =>
      _run((s) => s.write(key: key, value: _toKeep(value)));

  @override
  Future<void> delete(String key) async {
    Object? failure;
    StackTrace? failureTrace;
    if (!_useFallback) {
      try {
        await _primary.delete(key: key);
      } on PlatformException catch (error, stackTrace) {
        final fallback = _fallback;
        if (fallback == null || !_isMissingEntitlement(error)) {
          failure = error;
          failureTrace = stackTrace;
        } else {
          _useFallback = true;
        }
      }
    }
    final fallback = _fallback;
    if (fallback != null) {
      try {
        await fallback.delete(key: key);
      } on PlatformException catch (error, stackTrace) {
        failure ??= error;
        failureTrace ??= stackTrace;
      }
    }
    if (failure != null) {
      Error.throwWithStackTrace(failure, failureTrace!);
    }
  }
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

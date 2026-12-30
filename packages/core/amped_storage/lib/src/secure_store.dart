import "dart:convert";

import "package:amped_core/amped_core.dart";
import "package:amped_logging/amped_logging.dart";
import "package:flutter/foundation.dart" show visibleForTesting;
import "package:flutter/services.dart";
import "package:flutter_secure_storage/flutter_secure_storage.dart";

/// Where secrets are kept: passwords and tokens by name.
///
/// A store that can't be used gives an [AppError], and leaves what is saved as
/// it was. The failure is already logged, and neither the log nor the error
/// quotes a secret.
abstract interface class SecureStore {
  /// The secret saved under [key], or null when nothing is. An error is not a
  /// null: there may be a secret that can't be read now. Its cause is a
  /// [FormatException] when the secret is damaged and never will be.
  FutureResult<String?, AppError> read(String key);

  /// Saves [value] under [key], in place of what was there.
  FutureResult<void, AppError> write(String key, String value);

  /// Forgets [key].
  FutureResult<void, AppError> delete(String key);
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
    required this._platform,
    FlutterSecureStorage? storage,
    FlutterSecureStorage? fallback,
  }) : _primary = storage ?? _dataProtection,
       _fallback = storage == null ? (fallback ?? _login) : fallback;

  /// The Keychain's "entitlement missing" status, as the system reports it.
  /// The Flutter plugin surfaces it as `details` (and sometimes in the
  /// message) of an "Unexpected security result code" PlatformException.
  static const missingEntitlement = "-34018";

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

  final HostPlatform _platform;
  final FlutterSecureStorage _primary;
  final FlutterSecureStorage? _fallback;
  bool _useFallback = false;

  FlutterSecureStorage get _current =>
      _useFallback ? _fallback ?? _primary : _primary;

  /// What [action] gives, or what went wrong with the system's storage.
  static FutureResult<T, _StorageFailure> _attempt<T>(
    Future<T> Function() action,
  ) async {
    try {
      return Result.ok(await action());
    } on Exception catch (exception, stackTrace) {
      return Result.error(_StorageFailure(exception, stackTrace));
    }
  }

  /// [action] on the storage in use, and on the fallback from then on when the
  /// system refuses the first for want of the entitlement.
  FutureResult<T, _StorageFailure> _run<T>(
    Future<T> Function(FlutterSecureStorage storage) action,
  ) async {
    final Result<T, _StorageFailure> result = await _attempt(
      () => action(_current),
    );
    final fallback = _fallback;
    if (result.isSuccess ||
        _useFallback ||
        fallback == null ||
        !result.error.isMissingEntitlement) {
      return result;
    }
    _useFallback = true;
    return _attempt(() => action(fallback));
  }

  /// [result] for the caller, with its failure logged.
  static Result<T, AppError> _reported<T>(
    Result<T, _StorageFailure> result,
    String method,
  ) => result.fold(
    onSuccess: Result.ok,
    onError: (failure, _) {
      // Not through Guard, which logs the exception whole: the system's words
      // may quote what is kept.
      Arcane.log(
        "The secure storage failed",
        module: "SystemSecureStore",
        method: method,
        level: Level.warning,
        stackTrace: failure.stackTrace,
        metadata: {"error": failure.description},
        skipAutodetection: true,
      );
      return Result.error(
        UnexpectedError("The secure storage failed: ${failure.description}"),
      );
    },
  );

  /// Marks a secret kept as base64.
  static const _encoded = "amped:base64:";

  // The Linux plugin keeps every secret in one JSON text, and GNOME Keyring
  // loses a secret with a backslash in it when the keyring has no password, as
  // one set to unlock by itself has none. Base64 gives JSON nothing to escape.
  String _toKeep(String value) => _platform == HostPlatform.linux
      ? "$_encoded${base64Encode(utf8.encode(value))}"
      : value;

  static Result<String?, AppError> _fromKept(String? value) {
    if (value == null || !value.startsWith(_encoded)) return Result.ok(value);
    try {
      return Result.ok(
        utf8.decode(base64Decode(value.substring(_encoded.length))),
      );
    } on FormatException catch (_, stackTrace) {
      // The exception quotes the secret, so it goes no further.
      Arcane.log(
        "A saved secret is damaged",
        module: "SystemSecureStore",
        method: "read",
        level: Level.warning,
        stackTrace: stackTrace,
        skipAutodetection: true,
      );
      return const Result.error(
        UnexpectedError(
          "A saved secret is damaged",
          cause: FormatException("Not base64 of UTF-8 text"),
        ),
      );
    }
  }

  @override
  FutureResult<String?, AppError> read(String key) async {
    var kept = await _run((s) => s.read(key: key));
    final fallback = _fallback;
    if (kept.isSuccess &&
        kept.value == null &&
        !_useFallback &&
        fallback != null) {
      kept = await _attempt(() => fallback.read(key: key));
    }
    final result = _reported(kept, "read");
    return result.isFailure ? result : _fromKept(result.value);
  }

  @override
  FutureResult<void, AppError> write(String key, String value) async =>
      _reported(
        await _run((s) => s.write(key: key, value: _toKeep(value))),
        "write",
      );

  /// Forgets [key] in both keychains, the second also when the first fails.
  /// The error is of the first that did.
  @override
  FutureResult<void, AppError> delete(String key) async {
    final fallback = _fallback;
    Result<void, _StorageFailure> result = const Result.ok(null);
    if (!_useFallback) {
      result = await _attempt(() => _primary.delete(key: key));
      if (fallback != null &&
          result.isFailure &&
          result.error.isMissingEntitlement) {
        _useFallback = true;
        result = const Result.ok(null);
      }
    }
    if (fallback != null) {
      final second = await _attempt(() => fallback.delete(key: key));
      if (result.isSuccess) result = second;
    }
    return _reported(result, "delete");
  }
}

/// What the system's storage threw, with a [description] that is safe to log.
class _StorageFailure {
  /// The failure that [exception] tells of.
  const _StorageFailure(this.exception, this.stackTrace);

  /// What was thrown. Its message and details may quote what is kept: the
  /// Linux plugin's does when it can't read its JSON.
  final Exception exception;

  /// Where it was thrown.
  final StackTrace stackTrace;

  /// Whether macOS refused for want of the entitlement
  /// ([SystemSecureStore.missingEntitlement]).
  bool get isMissingEntitlement => switch (exception) {
    PlatformException(:final code, :final message, :final details) =>
      code == SystemSecureStore.missingEntitlement ||
          "$message $details".contains(SystemSecureStore.missingEntitlement),
    _ => false,
  };

  /// The system's error code, with its status number when it gave one, or the
  /// kind of exception.
  String get description => switch (exception) {
    PlatformException(:final code, details: final int status) =>
      "$code ($status)",
    PlatformException(:final code) => code,
    _ => "${exception.runtimeType}",
  };
}

/// Secrets held in memory, for tests and previews.
@visibleForTesting
class MemorySecureStore implements SecureStore {
  /// A store that starts with [initial].
  MemorySecureStore([Map<String, String> initial = const {}])
    : _values = {...initial};

  final Map<String, String> _values;

  @override
  FutureResult<String?, AppError> read(String key) async =>
      Result.ok(_values[key]);

  @override
  FutureResult<void, AppError> write(String key, String value) async {
    _values[key] = value;
    return const Result.ok(null);
  }

  @override
  FutureResult<void, AppError> delete(String key) async {
    _values.remove(key);
    return const Result.ok(null);
  }
}

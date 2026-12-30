import "dart:convert";

import "package:amped_core/amped_core.dart";
import "package:amped_logging/amped_logging.dart";
import "package:amped_media_source/amped_media_source.dart";
import "package:amped_storage/amped_storage.dart";
import "package:flutter/foundation.dart";

import "remote_location.dart";

export "package:amped_media_source/amped_media_source.dart"
    show RemoteAuthException;

/// A name and password for a network share.
@immutable
class RemoteLogin {
  const RemoteLogin(this.user, this.password);

  final String user;
  final String password;

  @override
  bool operator ==(Object other) =>
      other is RemoteLogin && other.user == user && other.password == password;

  @override
  int get hashCode => Object.hash(user, password);
}

/// What the sign-in dialog is shown for.
@immutable
class RemoteLoginRequest {
  const RemoteLoginRequest(
    this.server, {
    this.source,
    this.login,
    this.error,
    this._isWanted,
  });

  /// The server, without credentials: `smb://nas`.
  final String server;

  /// The name of the media source the login is for, or null for an address
  /// that is of no source.
  final String? source;

  /// The name and password to start with: the ones saved before.
  final RemoteLogin? login;

  /// Why the earlier sign-in failed, when one did.
  final String? error;

  final bool Function()? _isWanted;

  /// Whether the answer is still of use. A question that is not is not asked,
  /// and gives way to the next when it is open.
  bool get isWanted => _isWanted?.call() ?? true;

  /// Whether the login goes to the server unencrypted: over WebDAV without
  /// HTTPS.
  bool get sentOpenly {
    final location = RemoteLocation.tryParse(server);
    return location != null &&
        location.scheme == RemoteScheme.webdav &&
        !location.secure;
  }
}

/// The question for a login did not get to the user, or was taken from them:
/// not wanted any more, or there was nobody to ask. Not a Cancel, which is the
/// user's.
class RemoteLoginNotAsked implements Exception {
  const RemoteLoginNotAsked();
}

/// The question for a login came while the app is in the background: it is put
/// off until the user is back.
class RemoteLoginPostponed implements Exception {
  const RemoteLoginPostponed();
}

/// Asks the user to sign in; null when they cancel. Throws a
/// [RemoteLoginNotAsked] when they did not get to answer, and a
/// [RemoteLoginPostponed] when they are to be asked later.
typedef RemoteLoginPrompt = Future<RemoteLogin?> Function(
  RemoteLoginRequest request,
);

/// Where the names and passwords of network shares are kept, by server.
abstract class RemoteCredentialStore {
  /// The login of [server], or null when none is saved. Throws a
  /// [SourceException] of [SourceProblem.passwordStoreUnavailable] when that
  /// can't be told now: there may be one, which must not be written over with
  /// less.
  Future<RemoteLogin?> read(String server);

  /// Saves the login of [server]. Throws as [read] does when it can't be
  /// saved; the one that was there stays.
  Future<void> write(String server, RemoteLogin login);

  /// Forgets the login of [server]. A failure is only logged.
  Future<void> delete(String server);
}

/// Keeps them in the system's secure storage: the Keychain on macOS, the
/// Credential Manager on Windows, the Secret Service (libsecret) on Linux.
class SecureCredentialStore implements RemoteCredentialStore {
  SecureCredentialStore({SecureStore? storage})
    : _storage = storage ?? SystemSecureStore(platform: HostPlatform.current());

  final SecureStore _storage;

  static String _key(String server) => "amped.remote.$server";

  static const _unavailable = SourceException.problem(
    SourceProblem.passwordStoreUnavailable,
  );

  @override
  Future<RemoteLogin?> read(String server) async {
    final saved = await _storage.read(_key(server));
    if (saved.isFailure) {
      // A damaged login is lost, and a new one may take its place.
      if (saved.error.cause is FormatException) return null;
      throw _unavailable;
    }
    final text = saved.value;
    if (text == null) return null;
    try {
      final json = jsonDecode(text) as Map<String, dynamic>;
      return RemoteLogin(json["user"] as String, json["password"] as String);
    } on Object catch (error) {
      Arcane.log(
        "Could not read the saved login",
        // The error may quote the login it could not make sense of.
        metadata: {"server": server, "error": "${error.runtimeType}"},
        level: Level.warning,
        module: "RemoteCredentials",
      );
      return null;
    }
  }

  @override
  Future<void> write(String server, RemoteLogin login) async {
    final saved = await _storage.write(
      _key(server),
      jsonEncode({"user": login.user, "password": login.password}),
    );
    if (saved.isFailure) throw _unavailable;
  }

  @override
  Future<void> delete(String server) async {
    final deleted = await _storage.delete(_key(server));
    if (deleted.isSuccess) return;
    Arcane.log(
      "The login of a removed server is still saved",
      metadata: {"server": server},
      level: Level.warning,
      module: "RemoteCredentials",
    );
  }
}

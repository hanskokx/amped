import "dart:async";
import "dart:convert";
import "dart:io";

import "package:amped_library/amped_library.dart";
import "package:amped_logging/amped_logging.dart";
import "package:amped_storage/amped_storage.dart";
import "package:flutter/foundation.dart";
import "package:webos_bus/webos_bus.dart";

/// Lists the servers Amped is signed in to in webOS's Accounts app, and signs
/// out of one whose account is removed there. Amped does the signing in and
/// keeps the password; an account only names the server. The account type is
/// the one `flutter_webos_ce` packages with Amped.
class WebOSAccounts {
  WebOSAccounts(
    this._bus, {
    required this._store,
    required this._remotes,
    required this._hasPassword,
    required this._signOut,
    String? appId,
  }) : _appId = appId ?? Platform.environment["FLUTTER_WEBOS_APP_ID"];

  static const _service = "palm://com.palm.service.accounts";

  /// The account of each source, and what it was listed as.
  static const _listed = "webos.accounts";

  final WebOSBus _bus;
  final String? _appId;
  final KeyValueStore _store;
  final List<RemoteSourceConfig> Function() _remotes;
  final Future<bool> Function(String id) _hasPassword;
  final Future<void> Function(String id) _signOut;

  String get _template => "$_appId.account";

  /// One pass at a time: each reads and writes the list of accounts.
  Future<void> _last = Future.value();

  Future<void> _inTurn(Future<void> Function() pass) =>
      _last = _last.then((_) async {
        try {
          await pass();
        } on Object catch (error) {
          Arcane.log(
            "Could not reach webOS's accounts",
            metadata: {"error": "$error"},
            level: Level.warning,
            module: "WebOSAccounts",
          );
        }
      });

  /// Signs out of the servers whose accounts were removed, reads the sources
  /// with [restore], and lists them from then on, as [changes] tells of them.
  Future<void> follow(
    Listenable changes,
    Future<void> Function() restore,
  ) async {
    await forgetRemoved();
    await restore();
    changes.addListener(() => unawaited(sync()));
    unawaited(sync());
  }

  Future<void> forgetRemoved() => _inTurn(() async {
    final listed = _read();
    for (final source in [...listed.keys]) {
      if (!await _removed(listed[source]!.id)) continue;
      await _signOut(source);
      listed.remove(source);
      await _write(listed);
    }
  });

  Future<void> sync() => _inTurn(() async {
    final listed = _read();
    final remotes = {for (final remote in _remotes()) remote.id: remote};
    for (final source in [...listed.keys]) {
      final remote = remotes[source];
      if (remote != null && _label(remote) == listed[source]!.label) continue;
      await _bus.call("$_service/deleteAccount", {
        "accountId": listed[source]!.id,
      });
      listed.remove(source);
      await _write(listed);
    }
    for (final MapEntry(key: source, value: remote) in remotes.entries) {
      if (listed.containsKey(source) || !await _hasPassword(source)) continue;
      final id = await _create(remote);
      if (id == null) continue;
      listed[source] = (id: id, label: _label(remote));
      await _write(listed);
    }
  });

  /// What [remote] is listed as; the number changes with how that is written,
  /// so accounts already listed are made again.
  static String _label(RemoteSourceConfig remote) =>
      "2\n${remote.name}\n${remote.user}\n${remote.server}";

  Future<String?> _create(RemoteSourceConfig remote) async {
    final host = Uri.tryParse(remote.server)?.host;
    final server = host == null || host.isEmpty ? remote.server : host;
    // Some sources keep a token's name or an app's id where a user's goes.
    final named = switch (remote.type) {
      RemoteSourceType.plex || RemoteSourceType.soundcloud => false,
      _ => remote.user != LibrarySourceManager.podcastUser,
    };
    final username = named && remote.user.isNotEmpty
        ? "${remote.user}@$server"
        : server;
    // webOS takes one account of a name, and two sources may share a sign-in.
    for (var copy = 1; copy <= 5; copy++) {
      final answer = await _bus.call("$_service/createAccount", {
        "templateId": _template,
        "username": copy == 1 ? username : "$username ($copy)",
        "alias": remote.name,
        "capabilityProviders": <Object>[],
        "credentials": <String, Object>{},
      });
      if (answer case {"result": {"_id": final String id}}) return id;
      if (answer["errorCode"] != "DUPLICATE_ACCOUNT") break;
    }
    return null;
  }

  Future<bool> _removed(String id) async {
    final answer = await _bus.call("$_service/getAccountInfo", {
      "accountId": id,
    });
    if (answer["returnValue"] == true) {
      return answer["result"] is Map &&
          (answer["result"]! as Map)["beingDeleted"] == true;
    }
    // A refusal means gone only while the service knows the account type: an
    // account of a type it has not read is refused too.
    final types = await _bus.call("$_service/listAccountTemplates");
    return types["results"] is List &&
        (types["results"]! as List).any(
          (type) => type is Map && type["templateId"] == _template,
        );
  }

  Map<String, ({String id, String label})> _read() {
    final saved = _store.getString(_listed);
    if (saved == null) return {};
    try {
      return {
        for (final MapEntry(:key, :value)
            in (jsonDecode(saved) as Map<String, dynamic>).entries)
          key: (
            id: (value as Map)["id"] as String,
            label: value["label"] as String,
          ),
      };
    } on Object {
      return {};
    }
  }

  Future<void> _write(Map<String, ({String id, String label})> listed) =>
      _store.setString(
        _listed,
        jsonEncode({
          for (final MapEntry(:key, :value) in listed.entries)
            key: {"id": value.id, "label": value.label},
        }),
      );
}

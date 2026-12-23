import "dart:async";

import "package:amped_l10n/amped_l10n.dart";
import "package:amped_library/amped_library.dart";
import "package:amped_media_source/amped_media_source.dart";
import "package:amped_notifications/amped_notifications.dart";
import "package:amped_storage/amped_storage.dart";
import "package:flutter/foundation.dart";

import "../player/player_state.dart";

/// The login of a network share that playback stopped for while the app was in
/// the background: a notification says so, and the user is asked as soon as
/// the app is open, however it was opened. Once signed in, the same entry
/// plays.
///
/// It is given up when something else is played or made current. The place is
/// kept in the settings too, as the system may end an app that plays nothing.
class PostponedSignIn {
  PostponedSignIn({
    required this.player,
    required this.sources,
    required this.localizations,
    required this._store,
    required this._notices,
    required this._canAsk,
  });

  final PlayerState player;
  final LibrarySourceManager sources;
  final AppLocalizations localizations;
  final KeyValueStore _store;
  final PhoneNotificationsApi _notices;

  /// Whether a dialog can open now: the app is in front and has a screen.
  final bool Function() _canAsk;

  /// Where the [SourceLocation] of the entry is kept, which holds no login.
  @visibleForTesting
  static const String storeKey = "amped.postponed_sign_in";

  late final Listenable _playback = Listenable.merge([player, player.playlist]);

  String? _location;
  bool _asking = false;
  Set<String> _shares = const {};

  /// Playback stops at the entry at [location], the current one, until the
  /// user has signed in to its source.
  void postpone(String location) {
    _follow(location);
    unawaited(_store.setString(storeKey, location));
    _notify(location);
  }

  /// Takes up what the last run left, once the sources and the playlist are
  /// restored.
  Future<void> restore() async {
    final location = _store.getString(storeKey);
    if (location == null || _location != null) return;
    _follow(location);
    _dropIfStale();
    await ask();
  }

  /// Asks for the login that was put off, if there is one and the user is
  /// there, and plays the entry. A server that can't be reached now is tried
  /// again the next time the app is opened.
  Future<void> ask() async {
    final location = _location;
    if (location == null || _asking || !_canAsk()) return;
    unawaited(_notices.withdraw());
    if (!sources.isShareItem(location)) {
      _drop();
      return;
    }
    _asking = true;
    try {
      final answer = await sources.signInToShare(
        location,
        const RemoteAuthException("The sign-in was put off"),
        isWanted: () => _location == location,
      );
      if (_location != location) return;
      switch (answer) {
        case ShareSignIn.signedIn:
          _drop();
          await player.playIndex(player.playlist.current);
        case ShareSignIn.cancelled:
          _drop();
        case ShareSignIn.later:
          _notify(location);
        case ShareSignIn.unavailable:
          break;
      }
    } finally {
      _asking = false;
    }
  }

  /// Asks for permission to post notifications whenever a share is added from
  /// now on: only a share's login is ever put off.
  void watchShares() {
    _shares = _shareIds();
    sources.addListener(_sharesChanged);
  }

  Set<String> _shareIds() => {
    for (final remote in sources.remotes)
      if (remote.type.isShare) remote.id,
  };

  void _sharesChanged() {
    final before = _shares;
    _shares = _shareIds();
    if (_shares.difference(before).isNotEmpty) {
      unawaited(_notices.requestPermission());
    }
  }

  void _notify(String location) {
    final id = SourceLocation.parse(location)?.sourceId;
    for (final remote in sources.remotes) {
      if (remote.id == id) {
        unawaited(_notices.show(localizations.mobileSignInNotice(remote.name)));
      }
    }
  }

  void _follow(String location) {
    if (_location == null) _playback.addListener(_dropIfStale);
    _location = location;
  }

  /// Something else was chosen, or the entry plays after all.
  void _dropIfStale() {
    if (player.playing || player.playlist.currentEntry?.location != _location) {
      _drop();
    }
  }

  void _drop() {
    if (_location == null) return;
    _location = null;
    _playback.removeListener(_dropIfStale);
    unawaited(_store.remove(storeKey));
    unawaited(_notices.withdraw());
  }

  void dispose() {
    sources.removeListener(_sharesChanged);
    if (_location != null) _playback.removeListener(_dropIfStale);
  }
}

import "dart:async";

import "package:amped_core/amped_core.dart";
import "package:amped_library/amped_library.dart";
import "package:amped_logging/amped_logging.dart";
import "package:amped_media_source/amped_media_source.dart";
import "package:amped_playlist/amped_playlist.dart";
import "package:flutter/foundation.dart";

import "opened_track.dart";
import "video_engine.dart";

/// What a try at finding a track gives: what to open, the share's URL when it
/// is an item of a share's source, and whether it is AAC that only the video
/// engine plays from the file.
typedef _Found = ({String location, String? share, bool isLongAudio});

/// Finds what an entry of the playlist is played from, and by what: copies it
/// from a network share, or has it streamed, asks for a login that is missing,
/// and picks the engine.
class TrackOpener {
  /// Reads network shares through [remoteFiles].
  ///
  /// [resolveShare] gives the URL of an item of a share's source, with the
  /// login in it, or null for the item of another source. [signIn] asks for a
  /// login the share did not take. [resolveSource] gives the address a media
  /// server streams an item from. Without a [video] engine no video opens.
  TrackOpener({
    required this._remoteFiles,
    required this._resolveShare,
    required this._signIn,
    required this._resolveSource,
    required this._video,
  });

  static const String _module = "TrackOpener";

  /// The least time between two updates of [buffering].
  static const int _bufferingMilliseconds = 250;

  final RemoteFiles _remoteFiles;
  final Future<String?> Function(String location) _resolveShare;
  final ShareSignInHook _signIn;
  final Future<String> Function(String location) _resolveSource;
  final VideoEngine? _video;

  /// How the copy of the track being fetched from a network share is
  /// coming along; null when nothing is being fetched.
  final ValueNotifier<RemoteProgress?> buffering = ValueNotifier(null);

  /// Whether the login of the share source being played from is being tried on
  /// the server, which can take a while too.
  final ValueNotifier<bool> checkingLogin = ValueNotifier(false);

  /// When [buffering] was last updated, so it changes a few times a second.
  final Stopwatch _bufferingClock = Stopwatch();

  /// Finds what [entry] is played from. After each wait [isWanted] says whether
  /// it is still to be played; once it is not, nothing more is done or shown.
  ///
  /// An item of a share's source whose login is refused has the user asked for
  /// it, once each time it is opened.
  FutureResult<OpenedTrack, TrackOpenFailure> open(
    PlaylistEntry entry, {
    required bool Function() isWanted,
  }) async {
    bool signedIn = false;
    while (true) {
      try {
        final _Found? found = await _find(entry, isWanted);
        if (found == null) return const Result.error(TrackSuperseded());
        return await _route(entry, found, isWanted);
      } on Object catch (error, stackTrace) {
        if (!isWanted()) return const Result.error(TrackSuperseded());
        buffering.value = null;
        final ShareSignIn answer = entry.isSource && !signedIn
            ? await _askSignIn(entry, error, isWanted)
            : ShareSignIn.unavailable;
        if (!isWanted()) return const Result.error(TrackSuperseded());
        switch (answer) {
          case ShareSignIn.signedIn:
            signedIn = true;
            Arcane.log(
              "Opening the entry again, with the login given",
              level: Level.debug,
              module: _module,
              method: "open",
            );
          case ShareSignIn.cancelled || ShareSignIn.later:
            Arcane.log(
              "Leaving the entry, as its sign-in did not go on",
              level: Level.debug,
              module: _module,
              method: "open",
            );
            return const Result.error(TrackSignInDeclined());
          case ShareSignIn.unavailable:
            return _cannotOpen(entry, error, stackTrace);
        }
      }
    }
  }

  /// Takes back what [buffering] and [checkingLogin] show, as playback stops.
  void giveUp() {
    checkingLogin.value = false;
    buffering.value = null;
  }

  /// Lets go of the notifiers.
  void dispose() {
    buffering.dispose();
    checkingLogin.dispose();
  }

  /// Finds the file or address of [entry], copying it from a network share or
  /// having it streamed. Null when it is no longer wanted.
  Future<_Found?> _find(
    PlaylistEntry entry,
    bool Function() isWanted,
  ) async {
    // A network share source's track is read from the share like any other
    // file on one. Its URL holds the login.
    String? share;
    if (entry.isSource) {
      share = await _resolveShare(entry.location);
      if (!isWanted()) return null;
    }
    final String location = share ?? entry.location;
    final bool isRemote = RemoteFiles.isRemote(location);
    final bool isLongAudio =
        _video != null &&
        (!entry.isUrl || isRemote) &&
        Playlist.playsInVideoEngine(entry.location);
    if (!isRemote) {
      return (location: location, share: share, isLongAudio: isLongAudio);
    }
    // A video or audiobook on a network share is streamed from it; any
    // other track on one plays from a copy on this machine.
    final bool isStreamed =
        _video != null && (Playlist.isVideo(entry.location) || isLongAudio);
    // The files of a share are read without asking for a login: a source's
    // is asked for in [open], and saved to the source. A typed address may
    // ask.
    final bool ask = share == null;
    final String opened = isStreamed
        ? await _remoteFiles.stream(location, ask: ask)
        : await _fetch(location, isWanted, ask: ask);
    if (!isWanted()) return null;
    return (
      location: opened,
      share: share,
      // The copy's size tells whether it is long.
      isLongAudio: isStreamed
          ? isLongAudio
          : _video != null && Playlist.playsInVideoEngine(opened),
    );
  }

  /// Picks what plays [entry], which was [found].
  FutureResult<OpenedTrack, TrackOpenFailure> _route(
    PlaylistEntry entry,
    _Found found,
    bool Function() isWanted,
  ) async {
    final (:location, :share, :isLongAudio) = found;
    try {
      // A media server's AAC (audiobooks) is played by the video engine, from
      // the address it is streamed from, with no picture. So is a long AAC
      // file, an audiobook on this machine or a network share.
      final bool isSourceAudio =
          _video != null &&
          // A phone's own decoders play it.
          !MediaFiles.soLoudPlaysSystemAudio &&
          share == null &&
          SourceLocation.playsInVideoEngine(entry.location);
      final bool isFile =
          !entry.isUrl || RemoteFiles.isRemote(share ?? entry.location);
      final TrackRoute route;
      if (isSourceAudio || isLongAudio) {
        route = TrackRoute.videoSoundOnly;
      } else if (Playlist.isVideo(entry.location)) {
        route = TrackRoute.video;
      } else if (isFile && Playlist.needsDecoder(location)) {
        route = TrackRoute.decodedAudio;
      } else {
        route = TrackRoute.audio;
      }
      if (route == TrackRoute.video && _video == null) {
        Arcane.log(
          "There is no video engine to play the entry",
          level: Level.warning,
          module: _module,
          method: "open",
          metadata: {"location": _shown(entry.location)},
        );
        return const Result.error(TrackCannotOpen());
      }
      final String videoLocation = isSourceAudio
          ? await _resolveSource(entry.location)
          : location;
      if (!isWanted()) return const Result.error(TrackSuperseded());
      Arcane.log(
        "Opened the entry",
        level: Level.debug,
        module: _module,
        method: "open",
        metadata: {
          "route": route.name,
          "location": _shown(entry.location),
        },
      );
      return Result.ok(
        OpenedTrack(
          location: location,
          videoLocation: videoLocation,
          route: route,
          share: share,
        ),
      );
    } on Object catch (error, stackTrace) {
      // No login puts this right, so none is asked for.
      if (!isWanted()) return const Result.error(TrackSuperseded());
      return _cannotOpen(entry, error, stackTrace);
    }
  }

  /// Copies the file at [location], on a network share, to this machine, and
  /// shows how that comes along while it [isWanted]. [ask] is as for
  /// [RemoteFiles.fetch].
  Future<String> _fetch(
    String location,
    bool Function() isWanted, {
    required bool ask,
  }) async {
    _bufferingClock.reset();
    final String copy = await _remoteFiles.fetch(
      location,
      ask: ask,
      onProgress: (progress) {
        if (!isWanted()) return;
        final bool isFirst = !_bufferingClock.isRunning;
        if (!isFirst &&
            _bufferingClock.elapsedMilliseconds < _bufferingMilliseconds &&
            progress.received != progress.total) {
          return;
        }
        _bufferingClock
          ..reset()
          ..start();
        buffering.value = progress;
      },
    );
    if (isWanted()) {
      _bufferingClock.stop();
      buffering.value = null;
    }
    return copy;
  }

  /// Has the user asked for the login that opening [entry] failed with [error]
  /// for want of, if that is what it was. A question that fails is one that
  /// was not asked.
  Future<ShareSignIn> _askSignIn(
    PlaylistEntry entry,
    Object error,
    bool Function() isWanted,
  ) async {
    final Result<ShareSignIn, AppError> asked = await _trySignIn(
      entry,
      error,
      isWanted,
    );
    return asked.fold(
      onSuccess: (answer) => answer,
      onError: (_, _) {
        if (isWanted()) checkingLogin.value = false;
        return ShareSignIn.unavailable;
      },
    );
  }

  FutureResult<ShareSignIn, AppError> _trySignIn(
    PlaylistEntry entry,
    Object error,
    bool Function() isWanted,
  ) async {
    try {
      return Result.ok(
        await _signIn(
          entry.location,
          error,
          isWanted: isWanted,
          onChecking: ({required checking}) {
            if (isWanted()) checkingLogin.value = checking;
          },
        ),
      );
    } on Object catch (failure, stackTrace) {
      // An error from a share may quote its URL, password and all.
      final String text = Redaction.redactError(failure);
      Arcane.log(
        "Could not ask for the login of a network share",
        level: Level.warning,
        module: _module,
        method: "open",
        stackTrace: stackTrace,
        metadata: {"error": text},
      );
      return Result.error(UnexpectedError(text), stackTrace);
    }
  }

  /// [location] for the log, without its login. It is masked first: a password
  /// may hold an `@` and then a `/`, `?` or `#`, and [Uri] ends the login at
  /// that `@`.
  static String _shown(String location) {
    final String masked = Redaction.redact(location);
    final Uri? uri = Uri.tryParse(masked);
    return uri == null || uri.userInfo.isEmpty
        ? masked
        : "${uri.replace(userInfo: "")}";
  }

  /// Logs that [entry] could not be opened because of [error].
  Result<OpenedTrack, TrackOpenFailure> _cannotOpen(
    PlaylistEntry entry,
    Object error,
    StackTrace stackTrace,
  ) {
    Arcane.log(
      "Could not open the entry",
      level: Level.warning,
      module: _module,
      method: "open",
      stackTrace: stackTrace,
      // An error from a share may quote its URL, password and all.
      metadata: {
        "location": _shown(entry.location),
        "error": Redaction.redactError(error),
      },
    );
    return Result.error(const TrackCannotOpen(), stackTrace);
  }
}

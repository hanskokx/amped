import "dart:async";

import "package:amped_core/amped_core.dart";
import "package:amped_logging/amped_logging.dart";
import "package:amped_media_source/amped_media_source.dart";
import "package:amped_playlist/amped_playlist.dart";
import "package:flutter/foundation.dart";

import "eq_presets.dart";
import "equalizer_control.dart";
import "opened_track.dart";
import "play_requests.dart";
import "playback_outputs.dart";
import "progress_tracker.dart";
import "subtitle_loader.dart";
import "track_opener.dart";
import "video_engine.dart";
import "volume_control.dart";

/// A track that plays.
class StartedTrack {
  /// A track that is [length] long and took [route].
  const StartedTrack({
    required this.length,
    required this.resumedAt,
    required this.route,
  });

  /// How long it is; zero when that is not known.
  final Duration length;

  /// Where it was started, or null for its beginning.
  final Duration? resumedAt;

  /// What plays it.
  final TrackRoute route;
}

/// Why a track did not start. The log says what went wrong already.
sealed class TrackStartFailure {
  /// One of the reasons below.
  const TrackStartFailure();
}

/// It is no longer to be played: another was chosen, or playback stopped.
class StartSuperseded extends TrackStartFailure {
  /// Leaves the track to whatever took its place.
  const StartSuperseded();
}

/// The login it needs was not given. The next track may want the same login, so
/// playback does not move on to it.
class StartDeclined extends TrackStartFailure {
  /// Has playback stop.
  const StartDeclined();
}

/// It can't be played, and the next track may be.
class StartFailed extends TrackStartFailure {
  /// Has playback move on from [place].
  const StartFailed({required this.place});

  /// Where an entry that an engine could not play was in the playlist when it
  /// was opened. Null for one that was not opened at all.
  final int? place;
}

/// Starts an entry of the playlist: has it opened, settles where it starts and
/// with which preset, and gives it to the engine that plays it.
class TrackStarter {
  /// Starts entries of [playlist] that [opener] opens, on [outputs], for the
  /// latest of [requests].
  TrackStarter({
    required this._playlist,
    required this._opener,
    required this._subtitles,
    required this._equalizer,
    required this._outputs,
    required this._volume,
    required this._requests,
    required this._progress,
  });

  static const String _module = "TrackStarter";

  final Playlist _playlist;
  final TrackOpener _opener;
  final SubtitleLoader _subtitles;
  final EqualizerControl _equalizer;
  final PlaybackOutputs _outputs;
  final VolumeControl _volume;
  final PlayRequests _requests;
  final ProgressTracker _progress;

  /// Asked before a track of a remote source plays: where to start it
  /// instead of at the beginning (an episode the user left off), or null.
  /// Set by the app, which asks the user whether to continue there.
  Future<Duration?> Function(PlaylistEntry entry)? resumeOffer;

  /// Where the next [start] starts, when it plays the entry at that location.
  ({String location, Duration at})? _startNext;

  /// What [_startNext] held for the entry being played, kept for the retry
  /// from its downloaded copy.
  ({String location, Duration at})? _startingAt;

  /// The entry that was last opened, and where it was in the playlist then, or
  /// when its login had been asked for.
  ({PlaylistEntry entry, int index})? _opening;

  /// Has the next [start] of an entry at [location] start [at] that position,
  /// without asking [resumeOffer]. Starting any entry clears it.
  void startNextAt(String location, Duration at) =>
      _startNext = (location: location, at: at);

  /// Has the next [start] start where [startNextAt] had the last one start, as
  /// the same entry is tried again.
  void keepStart() => _startNext = _startingAt;

  /// Plays [entry], the playlist's current one, for [request], and calls
  /// [onFinished] when it ends by itself.
  ///
  /// With [silent] it starts at volume 0, for a track that plays on a device.
  /// With a [crossfade] length, the playing track fades out over it while this
  /// one fades in.
  FutureResult<StartedTrack, TrackStartFailure> start(
    PlaylistEntry entry,
    int request, {
    required bool silent,
    required VoidCallback onFinished,
    Duration? crossfade,
  }) async {
    final int index = _playlist.current;
    final startNext = _startNext;
    _startNext = null;
    // A source track's tags are in the cache; the notification wants them.
    if (entry.isSource) await _playlist.tagsRead(entry);
    if (!_requests.isCurrent(request)) return _superseded;
    _startingAt = startNext?.location == entry.location ? startNext : null;
    final Duration? resumeAt =
        _startingAt?.at ??
        (_progress.keeps(entry) ? await resumeOffer?.call(entry) : null);
    if (!_requests.isCurrent(request)) return _superseded;
    // AUTO loads the track's preset before it starts.
    if (_equalizer.auto) {
      final EqPreset? preset = await _equalizer.presetFor(entry);
      if (!_requests.isCurrent(request)) return _superseded;
      if (preset != null) _equalizer.apply(preset.preamp, preset.bands);
    }
    _opening = (entry: entry, index: index);
    final Result<OpenedTrack, TrackOpenFailure> opening = await _opener.open(
      entry,
      isWanted: () => _requests.isCurrent(request),
    );
    if (!_requests.isCurrent(request)) return _superseded;
    if (opening.isFailure) {
      switch (opening.error) {
        case TrackSuperseded():
          return _superseded;
        case TrackSignInDeclined():
          return const Result.error(StartDeclined());
        case TrackCannotOpen():
          _requests.loaded(request);
          return const Result.error(StartFailed(place: null));
      }
    }
    final OpenedTrack opened = opening.value;
    final int place = _opening!.index;
    final VideoEngine? video = _outputs.video;
    // Such a route is given only with a video engine.
    final bool onVideo =
        video != null &&
        (opened.route == TrackRoute.video ||
            opened.route == TrackRoute.videoSoundOnly);
    final Duration? length = onVideo
        ? await _playVideo(video, opened, request, silent, onFinished)
        : await _playAudio(opened, request, silent, onFinished, crossfade);
    _requests.loaded(request);
    if (!_requests.isCurrent(request)) return _superseded;
    // The engine has logged why.
    if (length == null) return Result.error(StartFailed(place: place));
    if (onVideo && opened.route == TrackRoute.video) {
      unawaited(_addSubtitles(entry, opened, video, request));
    }
    final Duration? resumedAt = resumeAt != null && resumeAt < length
        ? resumeAt
        : null;
    if (resumedAt != null) {
      onVideo ? video.seek(resumedAt) : _outputs.audio.seek(resumedAt);
    }
    Arcane.log(
      "Started the entry",
      level: Level.debug,
      module: _module,
      method: "start",
      metadata: {
        "route": opened.route.name,
        "resumed": "${resumedAt != null}",
      },
    );
    return Result.ok(
      StartedTrack(length: length, resumedAt: resumedAt, route: opened.route),
    );
  }

  /// Takes the [answer] to the question for the login that the entry being
  /// opened needs, and returns what comes of it. A login that is given once
  /// another entry has been made current counts as declined: that one is not
  /// played over.
  ShareSignIn signInAnswered(ShareSignIn answer) {
    final PlaylistEntry entry = _opening!.entry;
    _opening = (
      entry: entry,
      index: _playlist.entries.indexWhere((other) => identical(other, entry)),
    );
    if (answer != ShareSignIn.signedIn ||
        identical(_playlist.currentEntry, entry)) {
      return answer;
    }
    Arcane.log(
      "A login was given, but another entry is current by now",
      level: Level.debug,
      module: _module,
      method: "signInAnswered",
    );
    return ShareSignIn.cancelled;
  }

  static const Result<StartedTrack, TrackStartFailure> _superseded =
      Result.error(StartSuperseded());

  /// Has [video] play [opened]. Returns its length, or null when it could not
  /// be played or is no longer wanted.
  Future<Duration?> _playVideo(
    VideoEngine video,
    OpenedTrack opened,
    int request,
    bool silent,
    VoidCallback onFinished,
  ) async {
    // Its sound does not go through SoLoud, so there is nothing to fade.
    await _outputs.audio.stop();
    if (!_requests.isCurrent(request)) return null;
    _outputs.videoSoundOnly.value = opened.route == TrackRoute.videoSoundOnly;
    return video.play(
      opened.videoLocation,
      volume: silent ? 0 : _volume.localGain,
      speed: _outputs.speed,
      onFinished: onFinished,
    );
  }

  /// Has the audio engine play [opened], decoded first when it needs that.
  /// Returns its length, or null when it could not be played or is no longer
  /// wanted.
  Future<Duration?> _playAudio(
    OpenedTrack opened,
    int request,
    bool silent,
    VoidCallback onFinished,
    Duration? crossfade,
  ) async {
    final String? location = opened.route == TrackRoute.decodedAudio
        ? await _outputs.video?.extractAudio(opened.location)
        : opened.location;
    if (location == null || !_requests.isCurrent(request)) return null;
    return _outputs.audio.play(
      location,
      volume: silent ? 0 : _volume.localGain,
      speed: _outputs.speed,
      onFinished: onFinished,
      crossfade: crossfade,
    );
  }

  /// Adds the subtitle files beside the video of [entry], on this machine or on
  /// a share, as tracks to choose from.
  Future<void> _addSubtitles(
    PlaylistEntry entry,
    OpenedTrack opened,
    VideoEngine video,
    int request,
  ) async {
    final Result<void, AppError> added = await _subtitles.add(
      opened.share ?? entry.location,
      video,
      ask: opened.share == null,
      isWanted: () => _requests.isCurrent(request),
    );
    added.fold(
      onSuccess: (_) {},
      onError: (_, _) => Arcane.log(
        "The video plays without the subtitle files beside it",
        level: Level.debug,
        module: _module,
        method: "start",
      ),
    );
  }
}

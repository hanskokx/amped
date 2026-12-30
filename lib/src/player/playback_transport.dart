import "dart:async";

import "package:amped_logging/amped_logging.dart";
import "package:amped_playlist/amped_playlist.dart";
import "package:amped_video_cast/amped_video_cast.dart";
import "package:flutter/foundation.dart";

import "crossfade_rule.dart";
import "equalizer_control.dart";
import "opened_track.dart";
import "play_order.dart";
import "play_requests.dart";
import "playback_clock.dart";
import "playback_options.dart";
import "playback_outputs.dart";
import "progress_tracker.dart";
import "track_opener.dart";
import "track_starter.dart";
import "unplayable_tracks.dart";
import "video_engine.dart";
import "volume_control.dart";
import "window_layout.dart";

/// Plays, pauses and stops, and moves from one track to the next. Notifies when
/// it did; what its parts change by themselves, they tell their own listeners.
class PlaybackTransport extends ChangeNotifier {
  /// Plays the entries of [playlist] on [outputs]. The parts stay the caller's
  /// to dispose of, after this.
  PlaybackTransport({
    required this._playlist,
    required this._outputs,
    required this._requests,
    required this._clock,
    required this._order,
    required this._starter,
    required this._opener,
    required this._unplayable,
    required this._progress,
    required this._volume,
    required this._equalizer,
    required this._options,
    required this._layout,
  });

  static const String _module = "PlaybackTransport";

  final Playlist _playlist;
  final PlaybackOutputs _outputs;
  final PlayRequests _requests;
  final PlaybackClock _clock;
  final PlayOrder _order;
  final TrackStarter _starter;
  final TrackOpener _opener;
  final UnplayableTracks _unplayable;
  final ProgressTracker _progress;
  final VolumeControl _volume;
  final EqualizerControl _equalizer;
  final PlaybackOptions _options;
  final WindowLayout _layout;

  /// Whether a track plays. Setting it by itself does not notify.
  bool playing = false;

  /// Whether a track is paused. Setting it by itself does not notify.
  bool paused = false;

  /// What the play indicator shows: 0 playing, 1 paused, 2 stopped. Setting it
  /// by itself does not notify.
  int playIcon = 2;

  /// Sends the track that started to the device the last one played on.
  VoidCallback? castFollow;

  /// Counts the calls of [stop], which ask for silence: a sign-in that was put
  /// off is given up then.
  final ValueNotifier<int> stopRequests = ValueNotifier(0);

  /// Whether the next track to start goes to the device the last one did.
  bool _followsCast = false;

  /// The request whose track already crossfaded, or was found not to, so
  /// the ticker decides only once per track.
  int _crossfadeChecked = -1;

  bool get _isActive => playing || paused;

  /// The Play button: resumes when paused, restarts the current track when
  /// playing, otherwise starts the current (or first) track. In shuffle mode
  /// with no track picked or selected yet, it starts a random track.
  void togglePlay() {
    if (paused) {
      _log("Resuming playback", "togglePlay");
      paused = false;
      playing = true;
      playIcon = 0;
      _outputs.setPaused(false);
      _clock.start(_tick);
      notifyListeners();
      return;
    }
    if (_playlist.isEmpty) return;
    if (_order.shuffle &&
        !_playlist.hasChosenCurrent &&
        _playlist.selected.isEmpty) {
      unawaited(playIndex(_playlist.randomIndex()));
      return;
    }
    unawaited(playIndex(_playlist.current < 0 ? 0 : _playlist.current));
  }

  /// Makes entry [index] current and plays it from the start. Unplayable
  /// entries are skipped, like the original moving on to the next title.
  ///
  /// With a [crossfade] length, the playing track fades out over it while
  /// this one fades in.
  Future<void> playIndex(int index, {Duration? crossfade}) async {
    if (index < 0 || index >= _playlist.length) return;
    _log("Playing an entry", "playIndex", {"index": "$index"});
    // Skipping away from a track: that is where it was left.
    if (_isActive) _progress.report();
    final int request = _requests.begin();
    _opener.checkingLogin.value = false;
    // A cast goes on with this track.
    final VideoCast? cast = _outputs.cast;
    if (cast != null && (_outputs.casting || cast.connecting)) {
      _followsCast = true;
      cast.hold();
    }
    _playlist.setCurrent(index);
    final PlaylistEntry entry = _playlist.currentEntry!;
    final started = await _starter.start(
      entry,
      request,
      silent: _followsCast,
      onFinished: () => _onTrackFinished(request),
      crossfade: crossfade,
    );
    if (!_requests.isCurrent(request)) return;
    started.fold(
      onSuccess: (track) => _started(entry, track),
      onError: (failure, _) => _notStarted(entry, failure),
    );
  }

  /// The Pause button: toggles pause while a track is playing.
  void pause() {
    if (!_isActive) return;
    paused = !paused;
    playing = !paused;
    playIcon = paused ? 1 : 0;
    _log("Switching pause", "pause", {"paused": "$paused"});
    _outputs.setPaused(paused);
    if (paused) {
      _progress.report();
      _clock.stop();
    } else {
      _clock.start(_tick);
    }
    notifyListeners();
  }

  /// The Stop button: ends playback, and gives up a track being opened.
  void stop() {
    stopRequests.value++;
    _halt();
  }

  /// Shift+V (`BUTTON4_SHIFT`): fades the volume out, then stops.
  Future<void> fadeOutAndStop() async {
    if (!playing) {
      stop();
      return;
    }
    _log("Fading out before stopping", "fadeOutAndStop");
    final int request = _requests.current;
    await _volume.fadeOut(isWanted: () => _requests.isCurrent(request));
    if (!_requests.isCurrent(request)) return;
    stop();
    _outputs.setVolume(_volume.localGain);
  }

  /// Goes to entry [index]: plays it when a track is playing or paused,
  /// otherwise just makes it current. A negative one is ignored.
  void skipTo(int index) {
    if (index < 0) return;
    if (_isActive) {
      unawaited(playIndex(index));
    } else {
      _playlist.setCurrent(index);
      unawaited(_equalizer.applyForCurrent());
    }
  }

  /// Pauses the playback here, as the track went to a device.
  void castStarted() {
    _log("A device took the track", "castStarted");
    _pauseEngines();
    notifyListeners();
  }

  /// Brings the track back here, at [at] and paused as the device had it.
  void castEnded(Duration at, {required bool wasPaused}) {
    if (!_isActive) return;
    _log("The track is back from the device", "castEnded", {
      "paused": "$wasPaused",
    });
    final VideoEngine? video = _outputs.video;
    _outputs.setVolume(_volume.localGain);
    // A station has no position to go back to.
    final Duration length = _playlist.currentEntry?.duration ?? Duration.zero;
    final Duration? seekTo = length > Duration.zero ? at : null;
    if (video != null && video.active) {
      if (seekTo != null) video.seek(seekTo);
      video.setPaused(wasPaused);
    } else {
      if (seekTo != null) _outputs.audio.seek(seekTo);
      _outputs.audio.setPaused(wasPaused);
    }
    if (seekTo != null) {
      _clock.elapsedSec = at.inSeconds;
      _progress.report(at: seekTo);
    }
    // Paused at the device, or dropped by it: the buttons say so too.
    if (wasPaused && playing) {
      playing = false;
      paused = true;
      playIcon = 1;
      _clock.stop();
    }
    notifyListeners();
  }

  /// The device ended the track by itself.
  void castFinished() => _onTrackFinished(_requests.current);

  /// Shows [entry], which plays as [track].
  void _started(PlaylistEntry entry, StartedTrack track) {
    switch (track.route) {
      case TrackRoute.video:
        if (_options.videoAutoOpen) _layout.setVideoOpen(true);
      case TrackRoute.videoSoundOnly:
        break;
      case TrackRoute.audio || TrackRoute.decodedAudio:
        _closeVideo();
    }
    _startedPlaying(entry, track.length);
    final Duration? resumedAt = track.resumedAt;
    if (resumedAt != null) _resumedAt(resumedAt, track.length);
  }

  /// Moves on from [entry], which did not start, or stops.
  void _notStarted(PlaylistEntry entry, TrackStartFailure failure) {
    switch (failure) {
      case StartSuperseded():
        return;
      // The next entry may want the same login, so neither a Cancel nor a
      // question put off moves on to it.
      case StartDeclined():
        _halt();
      case StartFailed(:final place):
        final int index = place ?? _unplayable.placeOf(entry);
        // Another entry was made current without playing it: that one stays.
        if (place == null && index >= 0 && index != _playlist.current) {
          stop();
        } else {
          _skipUnplayable(index);
        }
    }
  }

  /// Shows [entry] as playing, [length] long.
  void _startedPlaying(PlaylistEntry entry, Duration length) {
    _progress.trackStarted(entry);
    _unplayable.forget();
    _playlist.updateEntry(entry, duration: length);
    // Pick up tags changed since the file was cached.
    unawaited(_playlist.refreshTags(entry));
    playing = true;
    paused = false;
    playIcon = 0;
    _clock.reset();
    _clock.start(_tick);
    if (_followsCast) {
      // It plays on the device; here it only keeps time.
      _followsCast = false;
      _pauseEngines();
      castFollow?.call();
    }
    notifyListeners();
  }

  /// Shows the playback as already [resumeAt] into the [length] long track.
  void _resumedAt(Duration resumeAt, Duration length) {
    _progress.resumedAt(resumeAt);
    // While casting, the ticker follows the device's position, and the app
    // sends the track there from where the player is.
    if (_outputs.casting) _outputs.cast?.seek(resumeAt);
    _clock.resumedAt(resumeAt, length);
    notifyListeners();
  }

  /// Stops at entry [index], which could not be played, and moves on to
  /// the one after it — unless the stream that failed has a downloaded
  /// copy by now, which then plays from its file instead.
  void _skipUnplayable(int index) {
    final PlaylistEntry? entry = index >= 0 && index < _playlist.length
        ? _playlist.entryAt(index)
        : null;
    if (entry != null && _unplayable.shouldPlayDownload(entry)) {
      _starter.keepStart();
      unawaited(playIndex(index));
      return;
    }
    // While casting, the device waits for the next track: stopping here would
    // end the cast, and the one after it would sound on this machine.
    if (_outputs.casting) {
      if (!_playNextAfter(index)) stop();
      return;
    }
    stop();
    if (entry != null && _unplayable.onUnreadable != null) {
      final int request = _requests.current;
      unawaited(
        _unplayable.handled(entry, index).then((handled) {
          // Another track was chosen while it asked.
          if (!_requests.isCurrent(request)) return;
          if (!handled) _playNextAfter(index);
        }),
      );
      return;
    }
    _playNextAfter(index);
  }

  /// Plays the entry after the current one, unless that is [index], which
  /// failed. Returns whether there was one to play.
  bool _playNextAfter(int index) {
    final int next = _playlist.nextIndex(shuffle: false, repeat: false);
    if (next < 0 || next == index) return false;
    unawaited(playIndex(next));
    return true;
  }

  /// Called by the engine when request [request]'s track ends by itself, and
  /// by the ticker when the position has run past the track's length. Only
  /// the first call for the current request moves on.
  void _onTrackFinished(int request) {
    if (!_requests.isCurrent(request)) return;
    _log("The track ended", "_onTrackFinished");
    _progress.countPlay();
    _progress.report(finished: true);
    // Anything that follows (the next track, or a stop) supersedes this
    // request, so a second end report for the same track is ignored.
    _requests.supersede();
    if (_order.stopAfterCurrent) {
      _order.stopAfterCurrent = false;
      stop();
      return;
    }
    final int next = _order.afterTrack();
    if (next < 0) {
      stop();
    } else {
      unawaited(playIndex(next));
    }
  }

  /// Stops without [stop] having been asked for, as when a sign-in is put off.
  void _halt() {
    _log("Stopping playback", "_halt");
    if (_isActive) _progress.report();
    _requests.supersede();
    _opener.giveUp();
    _unplayable.forget();
    _followsCast = false;
    unawaited(_outputs.cast?.stop(silent: true));
    unawaited(_outputs.audio.stop());
    _closeVideo();
    playing = false;
    paused = false;
    _clock.reset();
    playIcon = 2;
    _clock.stop();
    notifyListeners();
  }

  /// Unloads the playing video, closing the Video window with it when
  /// [PlaybackOptions.videoAutoClose] is set (`VideoClose`).
  void _closeVideo() {
    final VideoEngine? video = _outputs.video;
    if (video == null) return;
    final bool wasPlaying = video.active;
    unawaited(video.stop());
    if (wasPlaying && _options.videoAutoClose) _layout.setVideoOpen(false);
  }

  /// Pauses the engines here alone, not the device.
  void _pauseEngines() {
    _outputs.audio.setPaused(true);
    _outputs.video?.setPaused(true);
  }

  /// Follows the playback position: moves on from a track that has ended or is
  /// about to, counts it, reports its place, and shows it.
  void _tick() {
    if (_requests.isLoading) return;
    final Duration elapsed = _outputs.position;
    final Duration? total = _playlist.currentEntry?.duration;
    if (playing && total != null && total > Duration.zero) {
      if (PlaybackClock.hasOverrun(elapsed, total)) {
        _log("The track ran past its length; taking it as finished", "_tick");
        _onTrackFinished(_requests.current);
        return;
      }
      if (!_outputs.onVideo &&
          !_outputs.casting &&
          _maybeCrossfade(elapsed, total)) {
        return;
      }
      if (ProgressTracker.playedEnough(elapsed, total)) _progress.countPlay();
    }
    if (playing && _progress.due(elapsed)) _progress.report(at: elapsed);
    // The clock tells its own listeners.
    _clock.show(elapsed);
  }

  /// Starts the next track fading in under the end of the current one, when
  /// crossfading is on, the track is long enough, and playback goes on
  /// after it; [elapsed] and [total] are the current track's.
  bool _maybeCrossfade(Duration elapsed, Duration total) {
    final int request = _requests.current;
    if (!_options.crossfade || _crossfadeChecked == request) return false;
    if (!CrossfadeRule.isDue(elapsed: elapsed, total: total)) return false;
    _crossfadeChecked = request;
    if (_order.stopAfterCurrent) return false;
    final int next = _order.afterTrack();
    if (next < 0) return false;
    if (!CrossfadeRule.canFadeInto(_playlist.entryAt(next).location)) {
      return false;
    }
    _log("Crossfading into the next track", "_maybeCrossfade", {
      "index": "$next",
    });
    // The new request supersedes the fading track's end report.
    final Duration left = total - elapsed;
    unawaited(
      playIndex(
        next,
        crossfade: left > Duration.zero
            ? left
            : const Duration(milliseconds: 1),
      ),
    );
    return true;
  }

  void _log(
    @mustBeConst String message,
    String method, [
    Map<String, String>? metadata,
  ]) => Arcane.log(
    message,
    level: Level.debug,
    module: _module,
    method: method,
    metadata: metadata,
  );

  /// Reports where the track was left, and stops the clock. The engines are to
  /// be stopped after this.
  @override
  void dispose() {
    if (_isActive) _progress.report();
    _clock.stop();
    stopRequests.dispose();
    super.dispose();
  }
}

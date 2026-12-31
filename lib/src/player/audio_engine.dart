import "dart:async";

import "package:amped_logging/amped_logging.dart";
import "package:amped_media_source/amped_media_source.dart";
import "package:flutter/foundation.dart";
import "package:flutter_soloud/flutter_soloud.dart";

import "equalizer.dart";
import "network_stream.dart";

/// What the playing live stream says about itself: what is on now and the
/// bitrate and sample rate the station announces.
@immutable
class StreamInfo {
  const StreamInfo(
    this.location, {
    this.title,
    this.bitrate,
    this.sampleRate,
  });

  /// The URL that is playing.
  final String location;

  /// The station's current `StreamTitle`, usually "Artist - Title"; null
  /// until it sends one.
  final String? title;

  /// kbps (`icy-br`), or null.
  final int? bitrate;

  /// Hz (`icy-sr`), or null.
  final int? sampleRate;

  StreamInfo withTitle(String? title) => StreamInfo(
    location,
    title: title,
    bitrate: bitrate,
    sampleRate: sampleRate,
  );
}

/// Plays one track at a time through SoLoud, or two while crossfading from
/// one to the next.
///
/// Local files stream from disk. A live HTTP stream (a Shoutcast or Icecast
/// station) is fed to a SoLoud buffer stream as it arrives; other URLs are
/// downloaded first.
class AudioEngine {
  SoLoud get _soloud => SoLoud.instance;

  AudioSource? _source;
  SoundHandle? _handle;
  bool _ready = false;

  /// Whether [setPaused] has paused playback. A deliberately paused engine is
  /// skipped by the device watch, whose device stops by design while paused.
  bool _paused = false;

  /// The connection feeding the playing live stream, if one is playing.
  NetworkStream? _stream;
  StreamSubscription<Uint8List>? _streamData;

  /// The buffer stream of the last live stream started.
  AudioSource? _liveSource;

  /// What the playing live stream says about itself; null when no live
  /// stream plays.
  final ValueNotifier<StreamInfo?> streamInfo = ValueNotifier(null);

  /// Whether a track that is not on this machine is being loaded — a URL
  /// downloading, a live stream connecting — so its audio has not started
  /// yet. False for files on this disk, and once the audio starts, errors
  /// or stops.
  final ValueNotifier<bool> loading = ValueNotifier(false);

  /// The track fading out under the current one while crossfading.
  AudioSource? _outgoingSource;
  SoundHandle? _outgoingHandle;

  /// Measures the current track's fade-in, and how long it lasts, while
  /// the track is fading in.
  Stopwatch? _fadeIn;
  Duration _fadeInLength = Duration.zero;

  /// The player's volume (0..1), before the EQ preamp.
  double _volume = 1;

  /// The EQ preamp's gain while the EQ is active, else 1.
  double _preamp = 1;

  /// The playback rate the current track plays at, 1 being normal.
  double _speed = 1;

  /// Whether [keepPitch] is on.
  bool _keepPitchEnabled = true;

  /// How many visualizations want samples ([startVisualization]).
  int _visUsers = 0;
  StreamSubscription<AudioVisualizationData>? _visSubscription;
  (Float32List, Float32List)? _visSamples;

  /// The last EQ settings, applied again once the device starts.
  ({bool enabled, int preamp, List<int> bands})? _eq;

  /// Diagnostics for the output device: what the backend reports about it,
  /// and a watch on its state while a voice plays, so a stop the backend
  /// does not report is logged too (see [_startDeviceDiagnostics]).
  StreamSubscription<AudioDeviceNotification>? _deviceEvents;
  StreamSubscription<AudioDeviceStartFailure>? _deviceFailures;
  Timer? _deviceWatch;
  AudioDeviceState? _watchedStop;

  /// Starts the audio device. Returns whether audio is available.
  Future<bool> init() async {
    if (_ready) return true;
    try {
      await _soloud.init();
      _ready = true;
      _startDeviceDiagnostics();
      final eq = _eq;
      if (eq != null) {
        setEqualizer(enabled: eq.enabled, preamp: eq.preamp, bands: eq.bands);
      }
      if (_visUsers > 0) _enableVisualization();
    } on Object catch (error) {
      Arcane.log(
        "Audio unavailable",
        metadata: {"error": "$error"},
        level: Level.warning,
        module: "AudioEngine",
      );
    }
    return _ready;
  }

  /// Logs what the output device does, so a silence can be traced back:
  /// every notification the backend sends about the device, every automatic
  /// start that failed, and — while a voice plays and is not paused — the
  /// device state every two seconds. The watch catches a device that stops
  /// without a notification, which happens on macOS when the backend cannot
  /// switch the output over to another device.
  void _startDeviceDiagnostics() {
    _deviceEvents ??= _soloud.audioDeviceNotifications.listen((event) {
      Arcane.log(
        "Output device notification",
        module: "AudioEngine",
        metadata: {
          "notification": event.name,
          "deviceState": _deviceState.name,
          "playing": _playing,
        },
      );
    });
    _deviceFailures ??= _soloud.audioDeviceStartFailures.listen((failure) {
      Arcane.log(
        "The output device could not start",
        level: Level.warning,
        module: "AudioEngine",
        metadata: {"failure": failure.name, "playing": _playing},
      );
    });
    _deviceWatch ??= Timer.periodic(const Duration(seconds: 2), (_) {
      // A paused engine is meant to idle-stop, so that is not a silence.
      if (!_playing || _paused) return;
      final state = _deviceState;
      if (state == AudioDeviceState.started) {
        _watchedStop = null;
        return;
      }
      // Only a settled stop is the anomaly; starting and stopping pass by.
      if (state != AudioDeviceState.stopped) return;
      // Log a stop once, not every tick it lasts.
      if (state == _watchedStop) return;
      _watchedStop = state;
      Arcane.log(
        "The output device stopped while playing",
        level: Level.warning,
        module: "AudioEngine",
        metadata: {"deviceState": state.name},
      );
    });
  }

  /// Opens the output device again, after something else took it over.
  Future<void> reopenOutput() async {
    if (_ready) await _soloud.changeDevice();
  }

  /// The state of the output device, as the backend reports it.
  AudioDeviceState get _deviceState => _soloud.getAudioDeviceState();

  /// Cancels the device diagnostics, so nothing listens to the engine once
  /// it is done with.
  void dispose() {
    unawaited(_deviceEvents?.cancel());
    unawaited(_deviceFailures?.cancel());
    _deviceWatch?.cancel();
    _deviceWatch = null;
    _deviceEvents = null;
    _deviceFailures = null;
  }

  /// Plays [location] (a path or URL) from the start, replacing whatever was
  /// playing, and calls [onFinished] when it ends by itself. Returns the
  /// track length, or `null` when it could not be played.
  ///
  /// With a [crossfade] length, the playing track fades out over that time
  /// instead of stopping, and the new one fades in over it once loaded.
  Future<Duration?> play(
    String location, {
    required double volume,
    required double speed,
    required VoidCallback onFinished,
    Duration? crossfade,
  }) async {
    // Taken before anything is awaited: a later play or stop supersedes
    // this one, which then leaves nothing of its own playing.
    final token = ++_playToken;
    // Any track still loading belongs to a play this one supersedes.
    loading.value = false;
    if (!await init()) return null;
    if (token != _playToken) return null;
    if (crossfade != null && crossfade > Duration.zero && _playing) {
      await _fadeOutCurrent(crossfade);
    } else {
      await _release();
    }
    if (token != _playToken) return null;
    final AudioSource source;
    NetworkStream? stream;
    try {
      final opened = await _openSource(
        location,
        // A play this one superseded must not light the flag again: nothing
        // would clear it.
        onWaiting: () {
          if (token == _playToken) loading.value = true;
        },
      );
      source = opened.source;
      stream = opened.stream;
    } on Object catch (error) {
      if (token != _playToken) return null;
      loading.value = false;
      Arcane.log(
        "Could not open the stream",
        level: Level.warning,
        module: "AudioEngine",
        metadata: {"location": location, "error": "$error"},
      );
      return null;
    }
    if (token != _playToken) {
      // Another track (or a stop) came while this one loaded: it must not
      // start, or it would play on, unknown to the engine, over the other.
      await _closeLoaded(source, stream);
      return null;
    }
    loading.value = false;
    _source = source;
    // This track starts unpaused, whatever paused the one before it.
    _paused = false;
    unawaited(
      source.allInstancesFinished.first.then((_) {
        // Stopping clears _source first, so only a natural end gets here.
        if (identical(_source, source)) onFinished();
      }),
    );
    _volume = volume;
    _speed = speed;
    if (crossfade != null && crossfade > Duration.zero) {
      final handle = _soloud.play(source, volume: 0);
      _handle = handle;
      _soloud.setRelativePlaySpeed(handle, speed);
      _keepPitch(speed);
      _soloud.fadeVolume(handle, volume * _preamp, crossfade);
      _fadeIn = Stopwatch()..start();
      _fadeInLength = crossfade;
    } else {
      _fadeIn = null;
      _handle = _soloud.play(source, volume: volume * _preamp);
      if (speed != 1) _soloud.setRelativePlaySpeed(_handle!, speed);
      _keepPitch(speed);
    }
    // A live stream has no length; the player then shows no seek position.
    return stream != null ? Duration.zero : _soloud.getLength(source);
  }

  /// Opens [location] for playback: resolves it (a source location is
  /// signed just now, a downloaded copy resolves to its file), expands a
  /// playlist link, then loads it — a live stream connects and plays as it
  /// arrives, other URLs download first, a file on this disk opens from
  /// disk. Calls [onWaiting] once the location is known to be fetched over
  /// the network, before the fetch starts. Throws when it cannot be
  /// opened; a stream opened along the way is closed then.
  Future<({AudioSource source, NetworkStream? stream})> _openSource(
    String location, {
    required void Function() onWaiting,
  }) async {
    // A station link is often a .pls/.m3u that names the actual stream.
    location = await SourceLocation.resolve(location);
    // A URL is fetched over the network: its audio has not started yet.
    if (location.contains("://")) onWaiting();
    location = await NetworkStream.resolvePlaylist(location);
    NetworkStream? stream;
    try {
      if (NetworkStream.isHttp(location)) {
        final opened = await NetworkStream.open(location);
        if (opened.isLive) {
          stream = opened;
        } else {
          // A file with a length: download it, as before.
          opened.close();
        }
      }
      final AudioSource source;
      if (stream != null) {
        source = _openLiveStream(location, stream);
      } else if (location.contains("://")) {
        source = await _soloud.loadUrl(location, mode: LoadMode.disk);
      } else {
        source = await _soloud.loadFile(location, mode: LoadMode.disk);
      }
      return (source: source, stream: stream);
    } on Object {
      stream?.close();
      rethrow;
    }
  }

  /// Incremented by every [play] and [stop]; a [play] whose number is no
  /// longer current has been superseded.
  int _playToken = 0;

  /// Drops a source that was loaded but will not play.
  Future<void> _closeLoaded(AudioSource source, NetworkStream? stream) async {
    await _streamData?.cancel();
    _streamData = null;
    if (identical(_stream, stream)) _stream = null;
    stream?.close();
    try {
      await _soloud.disposeSource(source);
    } on Object {
      // Already gone.
    }
  }

  /// A buffer stream that plays [stream] (from [location]) as it arrives.
  /// The station's metadata blocks are taken out of the audio here and go
  /// to [streamInfo]; SoLoud detects the format (MP3, AAC, Ogg). When the
  /// server closes the connection the stream ends once what was received
  /// has played.
  AudioSource _openLiveStream(String location, NetworkStream stream) {
    final source = _soloud.setBufferStream(
      bufferingType: BufferingType.released,
      format: BufferType.auto,
    );
    _stream = stream;
    _liveSource = source;
    streamInfo.value = StreamInfo(
      location,
      bitrate: stream.bitrate,
      sampleRate: stream.sampleRate,
    );
    void onMetadata(IcyMetadata metadata) {
      final info = streamInfo.value;
      if (!identical(_stream, stream) || info == null) return;
      // An empty block keeps the title; a new one replaces it.
      if (metadata.title != null && metadata.title != info.title) {
        streamInfo.value = info.withTitle(metadata.title);
      }
    }

    _streamData = stream
        .audio(onMetadata: onMetadata)
        .listen(
          (chunk) {
            if (!identical(_stream, stream)) return;
            try {
              _soloud.addAudioDataStream(source, chunk);
            } on Object catch (error) {
              Arcane.log(
                "Stream stopped",
                level: Level.warning,
                module: "AudioEngine",
                metadata: {"error": "$error"},
              );
              _endLiveStream(source, stream);
            }
          },
          onError: (Object error) {
            Arcane.log(
              "Stream connection lost",
              level: Level.warning,
              module: "AudioEngine",
              metadata: {"error": "$error"},
            );
            _endLiveStream(source, stream);
          },
          onDone: () => _endLiveStream(source, stream),
          cancelOnError: true,
        );
    return source;
  }

  /// Marks [source]'s data as complete, so it ends when it has played out.
  void _endLiveStream(AudioSource source, NetworkStream stream) {
    if (!identical(_stream, stream)) return;
    unawaited(_streamData?.cancel());
    _streamData = null;
    _stream = null;
    stream.close();
    try {
      _soloud.setDataIsEnded(source);
    } on Object {
      // Already ended (or disposed).
    }
  }

  /// Moves the current track to the outgoing slot and fades it out over
  /// [time], then releases it. An earlier outgoing track stops right away.
  Future<void> _fadeOutCurrent(Duration time) async {
    await _stopOutgoing();
    final source = _source!;
    final handle = _handle!;
    _source = null;
    _handle = null;
    _fadeIn = null;
    _outgoingSource = source;
    _outgoingHandle = handle;
    _soloud.fadeVolume(handle, 0, time);
    _soloud.scheduleStop(handle, time);
    unawaited(
      Future<void>.delayed(time + const Duration(milliseconds: 100), () {
        if (identical(_outgoingSource, source)) return _stopOutgoing();
      }),
    );
  }

  Future<void> _stopOutgoing() async {
    final source = _outgoingSource;
    final handle = _outgoingHandle;
    _outgoingSource = null;
    _outgoingHandle = null;
    if (handle != null && _soloud.getIsValidVoiceHandle(handle)) {
      await _soloud.stop(handle);
    }
    if (source != null) await _soloud.disposeSource(source);
  }

  /// Whether a track is fading out under the current one.
  bool get crossfading {
    final handle = _outgoingHandle;
    return handle != null && _soloud.getIsValidVoiceHandle(handle);
  }

  /// The time left of the current track's fade-in, zero once it is done.
  Duration get _fadeInLeft {
    final fadeIn = _fadeIn;
    if (fadeIn == null) return Duration.zero;
    final left = _fadeInLength - fadeIn.elapsed;
    if (left > Duration.zero) return left;
    _fadeIn = null;
    return Duration.zero;
  }

  /// Sets the current track's volume to the player's volume times the
  /// preamp; during its fade-in, the fade aims for it instead (setting the
  /// volume does not stop a fade).
  void _applyVolume() {
    if (!_playing) return;
    final target = _volume * _preamp;
    final left = _fadeInLeft;
    if (left > Duration.zero) {
      _soloud.fadeVolume(_handle!, target, left);
    } else {
      _soloud.setVolume(_handle!, target);
    }
  }

  bool get _playing {
    final handle = _handle;
    return handle != null && _soloud.getIsValidVoiceHandle(handle);
  }

  void setPaused(bool paused) {
    _paused = paused;
    if (_playing) _soloud.setPause(_handle!, paused);
    if (crossfading) _soloud.setPause(_outgoingHandle!, paused);
    Arcane.log(
      paused ? "Playback paused" : "Playback resumed",
      module: "AudioEngine",
      metadata: {
        if (_ready) "deviceState": _deviceState.name,
      },
    );
  }

  /// Stops playback and releases the track (both tracks while crossfading).
  Future<void> stop() async {
    _playToken++;
    loading.value = false;
    await _release();
  }

  /// Releases what plays, without superseding a [play] that is starting.
  Future<void> _release() async {
    _fadeIn = null;
    await _stopOutgoing();
    final source = _source;
    final handle = _handle;
    _source = null;
    _handle = null;
    final stream = _stream;
    _stream = null;
    final data = _streamData;
    _streamData = null;
    await data?.cancel();
    stream?.close();
    streamInfo.value = null;
    if (handle != null && _soloud.getIsValidVoiceHandle(handle)) {
      await _soloud.stop(handle);
    }
    if (source != null) await _soloud.disposeSource(source);
  }

  void seek(Duration position) {
    // A live stream can't seek.
    if (!_playing || _isLiveStream) return;
    try {
      _soloud.seek(_handle!, position);
    } on Object catch (error) {
      Arcane.log(
        "Could not seek",
        level: Level.warning,
        module: "AudioEngine",
        metadata: {"error": "$error"},
      );
    }
  }

  /// [volume] is 0..1.
  void setVolume(double volume) {
    _volume = volume;
    _applyVolume();
  }

  /// Applies the Equalizer window's settings (the original's slider values,
  /// see [Equalizer]) as the original does: the preamp scales the signal,
  /// the 4Front ten-band EQ shapes it (reproduced by fitting a finer
  /// parametric EQ to its response), and a limiter keeps peaks below
  /// -0.6 dB. A flat or switched-off EQ leaves the audio untouched.
  void setEqualizer({
    required bool enabled,
    required int preamp,
    required List<int> bands,
  }) {
    _eq = (enabled: enabled, preamp: preamp, bands: List.of(bands));
    if (!_ready) return;
    final filters = _soloud.filters;
    final eq = filters.parametricEqFilter;
    final limiter = filters.limiterFilter;
    final active = Equalizer.isActive(
      enabled: enabled,
      preamp: preamp,
      bands: bands,
    );
    try {
      if (!active) {
        if (eq.isActive) eq.deactivate();
        if (limiter.isActive) limiter.deactivate();
        _preamp = 1;
      } else {
        if (!eq.isActive) {
          eq.activate();
          // Fine enough frequency bins (about 11 Hz) for the 70 Hz band.
          eq.stftWindowSize.value = 4096;
          eq.numBands.value = Equalizer.fitFrequencies.length.toDouble();
          for (final (i, frequency) in Equalizer.fitFrequencies.indexed) {
            eq.bandFreq(i).value = frequency;
            eq.bandQ(i).value = Equalizer.fitQ;
          }
        }
        final bandValues = [
          for (var i = 0; i < Equalizer.frequencies.length; i++)
            i < bands.length ? bands[i] : Equalizer.neutral,
        ];
        final gains = Equalizer.fittedGains(bandValues);
        for (final (i, gain) in gains.indexed) {
          eq.bandGain(i).value = gain;
        }
        if (!limiter.isActive) {
          limiter.activate();
          limiter.threshold.value = Equalizer.limiterThresholdDb;
          limiter.outputCeiling.value = Equalizer.limiterThresholdDb;
          limiter.releaseTime.value = Equalizer.limiterRelease.inMilliseconds
              .toDouble();
        }
        _preamp = Equalizer.preampGain(preamp);
      }
    } on Object catch (error) {
      Arcane.log(
        "Could not set the equalizer",
        metadata: {"error": "$error"},
        level: Level.warning,
        module: "AudioEngine",
      );
    }
    _applyVolume();
  }

  /// [speed] is the playback rate, 1 being normal.
  void setSpeed(double speed) {
    _speed = speed;
    if (_playing) _soloud.setRelativePlaySpeed(_handle!, speed);
    if (crossfading) _soloud.setRelativePlaySpeed(_outgoingHandle!, speed);
    if (_ready) _keepPitch(speed);
  }

  /// Whether changing the playback speed keeps the pitch of the track. When
  /// off, faster speeds raise the pitch and slower speeds lower it. Setting
  /// it while a track plays applies at once.
  bool get keepPitch => _keepPitchEnabled;

  set keepPitch(bool value) {
    if (_keepPitchEnabled == value) return;
    _keepPitchEnabled = value;
    if (_ready) _keepPitch(_speed);
  }

  /// SoLoud's speed control resamples, which moves the pitch with it. A
  /// shift of the opposite size on the mix brings the pitch back, while
  /// [keepPitch] is on and the speed is not normal.
  void _keepPitch(double speed) {
    try {
      final shift = _soloud.filters.pitchShiftFilter;
      if (speed == 1 || !_keepPitchEnabled) {
        if (shift.isActive) shift.deactivate();
        return;
      }
      if (!shift.isActive) shift.activate();
      shift.shift.value = 1 / speed;
    } on Object catch (error) {
      Arcane.log(
        "Could not keep the pitch at this speed",
        metadata: {"error": "$error"},
        level: Level.warning,
        module: "AudioEngine",
      );
    }
  }

  /// Starts capturing what plays for visualizations; pair each call with
  /// [stopVisualization].
  void startVisualization() {
    if (_visUsers++ == 0 && _ready) _enableVisualization();
  }

  void stopVisualization() {
    if (_visUsers == 0 || --_visUsers > 0) return;
    unawaited(_visSubscription?.cancel());
    _visSubscription = null;
    _visSamples = null;
    if (_ready) _soloud.setVisualizationEnabled(false);
  }

  /// The latest [visualizationWindow] samples of the left and right
  /// channels (-1..1) as the decoder produced them: the output with the
  /// volume and preamp taken back out, as the original's visualizations get
  /// the samples before the volume control. `null` until capturing starts.
  (Float32List, Float32List)? get visualizationSamples => _visSamples;

  /// The samples per visualization packet: enough for the 576-sample
  /// waveform of the original's visualization API.
  static const int visualizationWindow = 1024;

  void _enableVisualization() {
    try {
      _soloud.setVisualizationEnabled(
        true,
        windowSize: visualizationWindow,
        kind: VisualizationKind.wave,
        channel: VisualizationChannel.all,
      );
    } on Object catch (error) {
      Arcane.log(
        "Visualization unavailable",
        metadata: {"error": "$error"},
        level: Level.warning,
        module: "AudioEngine",
      );
      return;
    }
    _visSubscription ??= _soloud.audioVisualizationEvents.listen((data) {
      final wave = data.wave;
      if (wave.isEmpty) return;
      final gain = _volume * _preamp;
      final scale = gain > 0.01 ? 1 / gain : 0.0;
      Float32List unscaled(Float32List samples) {
        final out = Float32List(samples.length);
        for (var i = 0; i < out.length; i++) {
          out[i] = samples[i] * scale;
        }
        return out;
      }

      final left = unscaled(wave.first);
      _visSamples = (left, wave.length > 1 ? unscaled(wave[1]) : left);
    });
  }

  /// The playback position, or zero when nothing is playing.
  Duration get position {
    if (!_playing) return Duration.zero;
    final source = _source;
    // A released buffer stream's position stays 0; count what has played.
    if (source != null && _isLiveStream) {
      try {
        return _soloud.getStreamTimeConsumed(source);
      } on Object {
        return Duration.zero;
      }
    }
    return _soloud.getPosition(_handle!);
  }

  /// Whether the playing source is a live stream, also after its
  /// connection has closed.
  bool get _isLiveStream =>
      _liveSource != null && identical(_liveSource, _source);
}

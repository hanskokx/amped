import "dart:async";

import "package:amped_classic_skin/amped_classic_skin.dart";
import "package:amped_downloads/amped_downloads.dart";
import "package:amped_playback_preferences/amped_playback_preferences.dart";
import "package:amped_playlist/amped_playlist.dart";
import "package:amped_video_cast/amped_video_cast.dart";
import "package:amped_vis/amped_vis.dart";
import "package:flutter/foundation.dart";

import "audio_engine.dart";
import "eq_presets.dart";
import "equalizer_control.dart";
import "play_order.dart";
import "playback_clock.dart";
import "playback_options.dart";
import "playback_outputs.dart";
import "progress_tracker.dart";
import "track_starter.dart";
import "track_titles.dart";
import "unplayable_tracks.dart";
import "video_engine.dart";
import "volume_control.dart";

/// Forwards to [outputs].
mixin OutputsDelegate implements ClassicPlayer {
  /// The engines here, and the device a track is cast to.
  PlaybackOutputs get outputs;

  /// Whether what the video engine was last given is sound with no picture,
  /// such as an audiobook.
  ValueNotifier<bool> get videoSoundOnly => outputs.videoSoundOnly;

  /// The audio engine (exposed so the app can start the device early).
  AudioEngine get engine => outputs.audio;

  /// Draws video files' pictures; null when video is not available, and
  /// video files then do not play.
  VideoEngine? get video => outputs.video;

  /// The device the video plays on, when it is sent to one (Chromecast).
  /// While it [VideoCast.active], the video here is paused and the
  /// controls act on the device.
  @visibleForTesting
  VideoCast? get cast => outputs.cast;

  set cast(VideoCast? value) => outputs.cast = value;

  /// Whether the video plays on a device, or is moving between two.
  bool get casting => outputs.casting;

  /// Whether the playing track is a video (`video_isVideoPlaying`).
  bool get videoPlaying => outputs.onVideo;

  @override
  void startVisualization() => outputs.startVisualization();

  @override
  void stopVisualization() => outputs.stopVisualization();

  @override
  (Float32List, Float32List)? get visualizationSamples =>
      outputs.visualizationSamples;

  /// The playback rate, one of [playbackSpeeds]; 1 is normal.
  @override
  double get playbackSpeed => outputs.speed;

  @override
  List<double> get playbackSpeeds => PlaybackOutputs.speeds;

  /// Plays at the entry of [playbackSpeeds] closest to [value].
  @override
  void setPlaybackSpeed(double value) => outputs.setSpeed(value);
}

/// Forwards to [volumeControl].
mixin VolumeDelegate implements ClassicPlayer {
  /// The volume, here and on the device.
  VolumeControl get volumeControl;

  /// 0..255, volume.bmp row index maps `volume * 27 / 255`.
  @override
  int get volume => volumeControl.volume;

  /// Whether [volume] mirrors the device's own volume
  /// ([VolumeControl.followsSystemVolume]).
  set followsSystemVolume(bool value) =>
      volumeControl.followsSystemVolume = value;

  /// Takes a level (0..1) the system volume changed to, without sending it
  /// back to the system.
  void systemVolumeChanged(double level) => volumeControl.systemChanged(level);

  /// Called with the new level (0..1) when the slider moves, to pass it on
  /// to the system volume.
  set onVolumeSet(void Function(double level)? value) =>
      volumeControl.onVolumeSet = value;

  /// Up/Down arrows (`VOLUMEUP`/`DOWN`): about 2% per press.
  void volumeBy(int delta) => volumeControl.by(delta);

  @override
  void setVolume(int value) => volumeControl.set(value);

  /// Mutes, or brings back the volume from before.
  void toggleMute() => volumeControl.toggleMute();
}

/// Forwards to [clock].
mixin ClockDelegate implements ClassicPlayer {
  /// Where the playback is in the track.
  PlaybackClock get clock;

  /// 0..256 seek position, posbar thumb maps directly.
  @override
  int get position => clock.position;

  /// The elapsed time of the current track, in whole seconds.
  @override
  int get elapsedSec => clock.elapsedSec;

  @visibleForTesting
  set elapsedSec(int value) => clock.elapsedSec = value;

  /// Seeks the playing track to [at] (as far as its length allows).
  void seekTo(Duration at) => clock.seekTo(at);

  /// Seeks to [value] (0..256 of the track).
  @override
  void setSeek(int value) => clock.setSeek(value);
}

/// Forwards to [order].
mixin OrderDelegate implements ClassicPlayer {
  /// Which track comes next.
  PlayOrder get order;

  @override
  bool get shuffle => order.shuffle;

  @visibleForTesting
  set shuffle(bool value) => order.shuffle = value;

  @override
  bool get repeat => order.repeat;

  /// Switches [PlayOrder.stopAfterCurrent].
  void toggleStopAfterCurrent() => order.toggleStopAfterCurrent();

  @override
  void toggleShuffle() => order.toggleShuffle();

  @override
  void toggleRepeat() => order.toggleRepeat();

  /// What repeats: 0 nothing, 1 the playlist, -1 the track
  /// ([PlayOrder.repeatValue]).
  int get repeatValue => order.repeatValue;

  set repeatValue(int value) => order.repeatValue = value;
}

/// Forwards to [titles].
mixin TitlesDelegate implements ClassicPlayer {
  /// What the main window calls the track.
  TrackTitles get titles;

  /// The app's version, shown after the program name; empty until read.
  String get version => titles.version;

  set version(String value) => titles.version = value;

  /// The program name and version, shown when there is no track.
  String get idleTitle => titles.idleTitle;

  /// The song title shown in the main window ([TrackTitles.title]).
  @override
  String get title => titles.title;
}

/// Forwards to [equalizer].
mixin EqualizerDelegate implements ClassicPlayer {
  /// The equalizer's sliders and switches.
  EqualizerControl get equalizer;

  /// The Equalizer presets, saved in the same store.
  EqPresets get eqPresets => equalizer.presets;

  @override
  int get preamp => equalizer.preamp;

  @override
  List<int> get eqBands => equalizer.bands;

  @override
  bool get eqEnabled => equalizer.enabled;

  @override
  bool get eqAuto => equalizer.auto;

  @override
  void setPreamp(int value) => equalizer.setPreamp(value);

  @override
  void setEqBand(int index, int value) => equalizer.setBand(index, value);

  @override
  void setEqEnabled(bool value) => equalizer.setEnabled(value);

  @override
  void setEqAuto(bool value) => equalizer.setAuto(value);

  /// Applies an EQ preset (preamp plus the 10 bands).
  void applyEq(int preamp, List<int> bands) => equalizer.apply(preamp, bands);
}

/// Forwards to [starter].
mixin StarterDelegate {
  /// Starts one entry.
  TrackStarter get starter;

  /// Asked before a track of a remote source plays: where to start it
  /// ([TrackStarter.resumeOffer]).
  @visibleForTesting
  Future<Duration?> Function(PlaylistEntry entry)? get resumeOffer =>
      starter.resumeOffer;

  set resumeOffer(Future<Duration?> Function(PlaylistEntry entry)? value) =>
      starter.resumeOffer = value;

  /// Has the next [playIndex] of an entry at [location] start [at] that
  /// position, without asking [resumeOffer]. Playing any entry clears it.
  void startNextAt(String location, Duration at) =>
      starter.startNextAt(location, at);
}

/// Forwards to [unplayable].
mixin UnplayableDelegate {
  /// What becomes of a track that can't be played.
  UnplayableTracks get unplayable;

  /// Asked when a track can't be opened ([UnplayableTracks.onUnreadable]).
  set onUnreadable(
    Future<bool> Function(PlaylistEntry entry, int index)? value,
  ) => unplayable.onUnreadable = value;

  /// The offline downloads, to fall back to a downloaded copy
  /// ([UnplayableTracks.downloads]).
  DownloadService? get downloads => unplayable.downloads;

  set downloads(DownloadService? value) => unplayable.downloads = value;
}

/// Forwards to [progress].
mixin ProgressDelegate {
  /// Where the user is in a track, and what counts as played.
  ProgressTracker get progress;

  /// Told where the user is in a track that keeps its place
  /// ([ProgressTracker.progressReporter]).
  @visibleForTesting
  void Function(
    PlaylistEntry entry,
    Duration position,
    Duration length, {
    required bool finished,
  })?
  get progressReporter => progress.progressReporter;

  set progressReporter(
    void Function(
      PlaylistEntry entry,
      Duration position,
      Duration length, {
      required bool finished,
    })?
    value,
  ) => progress.progressReporter = value;

  /// Told when the current track counts as played
  /// ([ProgressTracker.playCounter]).
  @visibleForTesting
  void Function(PlaylistEntry entry)? get playCounter => progress.playCounter;

  set playCounter(void Function(PlaylistEntry entry)? value) =>
      progress.playCounter = value;

  /// Whether the local file at a location keeps its place
  /// ([ProgressTracker.keepsPlace]).
  set keepsPlace(bool Function(String location)? value) =>
      progress.keepsPlace = value;
}

/// Forwards to [options].
mixin OptionsDelegate
    implements ClassicPlayer, VideoSettings, PlaybackSettings {
  /// How playback behaves.
  PlaybackOptions get options;

  @override
  bool get videoAutoResume => options.videoAutoResume;

  @override
  bool get videoAutoOpen => options.videoAutoOpen;

  @override
  bool get videoAutoClose => options.videoAutoClose;

  @override
  bool get videoStopOnClose => options.videoStopOnClose;

  @override
  void setVideoAutoResume(bool value) => options.setVideoAutoResume(value);

  @override
  void setVideoAutoOpen(bool value) => options.setVideoAutoOpen(value);

  @override
  void setVideoAutoClose(bool value) => options.setVideoAutoClose(value);

  @override
  void setVideoStopOnClose(bool value) => options.setVideoStopOnClose(value);

  @override
  bool get autoResume => options.autoResume;

  @override
  void setAutoResume(bool value) => options.setAutoResume(value);

  @override
  bool get crossfade => options.crossfade;

  @override
  void setCrossfade(bool value) => options.setCrossfade(value);

  @override
  bool get keepPitch => options.keepPitch;

  @override
  void setKeepPitch(bool value) => options.setKeepPitch(value);

  @override
  bool get actualTime => options.actualTime;

  @override
  void setActualTime(bool value) => options.setActualTime(value);

  @override
  ClassicVisOptions get classicVis => options.classicVis;

  /// Sets [classicVis].
  void setClassicVis(ClassicVisOptions value) => options.setClassicVis(value);

  @override
  void cycleClassicVis() => options.cycleClassicVis();
}

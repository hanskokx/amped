import "dart:async";
import "dart:io";

import "package:amped_logging/amped_logging.dart";
import "package:audio_service/audio_service.dart";
import "package:flutter/foundation.dart";

import "../app/media_session.dart";

/// What the system's media controls ask for, as [AmpedAudioHandler] passes it
/// on: the commands `NowPlaying.handleCommand` takes.
typedef MediaCommand = void Function(String command, {double? position});

/// The player as the system sees it: the media notification and its service
/// on Android, Now Playing on the lock screen and in Control Center on iOS,
/// and the buttons of headsets and cars. Both systems tint their controls
/// from the cover themselves.
class AmpedAudioHandler extends BaseAudioHandler {
  /// Where the controls' commands go; set once the player is ready.
  MediaCommand? onCommand;

  void _send(String command, {double? position}) =>
      onCommand?.call(command, position: position);

  @override
  Future<void> play() async => _send("play");

  @override
  Future<void> pause() async => _send("pause");

  @override
  Future<void> skipToNext() async => _send("next");

  @override
  Future<void> skipToPrevious() async => _send("previous");

  @override
  Future<void> seek(Duration position) async =>
      _send("seek", position: position.inMilliseconds / 1000);

  @override
  Future<void> stop() async {
    _send("stop");
    await super.stop();
  }

  /// The app was swiped away: music that is playing goes on, anything else
  /// ends with it.
  @override
  Future<void> onTaskRemoved() async {
    if (!playbackState.value.playing) await stop();
  }
}

/// Publishes what `NowPlaying` says to [AmpedAudioHandler].
class MobileMediaSession implements MediaSession {
  MobileMediaSession(
    this.handler, {
    required this.artFolder,
    this.stopDelay = const Duration(milliseconds: 600),
  });

  final AmpedAudioHandler handler;

  /// Where covers are written for the system to read.
  final Future<Directory> Function() artFolder;

  /// How long a stop must last before the system hears of it.
  final Duration stopDelay;

  Timer? _stopTimer;
  MediaItem? _item;

  /// The `track` of [_item].
  Object? _track;

  /// How many covers are kept: the system may still be reading the last one.
  static const _keptCovers = 3;
  final List<File> _covers = [];

  @override
  Future<void> setNowPlaying(Map<String, Object?> info) async {
    final state = info["state"];
    _stopTimer?.cancel();
    final seconds = info["duration"] as int?;
    final title = info["title"] as String? ?? "";
    final artist = info["artist"] as String?;
    final album = info["album"] as String?;
    final duration = seconds == null || seconds <= 0
        ? null
        : Duration(seconds: seconds);
    final last = _item;
    final track = info["track"];
    final sameTrack = last != null && track == _track;
    final item = MediaItem(
      id: "$artist/$album/$title",
      title: title,
      artist: artist,
      album: album,
      duration: duration,
      // Another track starts without the last one's cover.
      artUri: sameTrack ? last.artUri : null,
    );
    // Remembered while stopped too: a track about to start is announced
    // stopped, and its cover arrives for that.
    _item = item;
    _track = track;
    if (state == "stopped") {
      // Skipping a track that can't play stops for a moment, and a stop ends
      // the Android service, which may not start again from the background.
      _stopTimer = Timer(stopDelay, _publishStopped);
      return;
    }
    mediaItem(item);
    final playing = state == "playing";
    handler.playbackState.add(
      PlaybackState(
        controls: [
          MediaControl.skipToPrevious,
          playing ? MediaControl.pause : MediaControl.play,
          MediaControl.skipToNext,
        ],
        androidCompactActionIndices: const [0, 1, 2],
        // A stream has no length to seek in.
        systemActions: {if (duration != null) MediaAction.seek},
        processingState: AudioProcessingState.ready,
        playing: playing,
        updatePosition: Duration(seconds: info["elapsed"] as int? ?? 0),
      ),
    );
  }

  void mediaItem(MediaItem item) => handler.mediaItem.add(item);

  void _publishStopped() {
    handler.playbackState.add(
      PlaybackState(processingState: AudioProcessingState.idle),
    );
  }

  @override
  Future<void> setArtwork(Uint8List? bytes) async {
    if (_item == null) return;
    final track = _track;
    Uri? art;
    if (bytes != null && bytes.isNotEmpty) {
      try {
        art = (await _keep(bytes)).uri;
      } on Object catch (error) {
        Arcane.log(
          "Could not keep the cover",
          metadata: {"error": "$error"},
          level: Level.warning,
          module: "MobileMediaSession",
        );
      }
    }
    // Another track may have started while the cover was written. The same
    // one may have been announced again, as playing.
    final item = _item;
    if (item == null || track != _track) return;
    final updated = MediaItem(
      id: item.id,
      title: item.title,
      artist: item.artist,
      album: item.album,
      duration: item.duration,
      artUri: art,
    );
    _item = updated;
    mediaItem(updated);
  }

  /// A file holding [bytes], named for them: the system keeps covers by
  /// address, so another picture needs another name.
  Future<File> _keep(Uint8List bytes) async {
    var hash = 0x811C9DC5;
    for (final byte in bytes) {
      hash = ((hash ^ byte) * 0x01000193) & 0xFFFFFFFF;
    }
    final folder = await artFolder();
    await folder.create(recursive: true);
    final file = File(
      "${folder.path}/${bytes.length}-${hash.toRadixString(16)}",
    );
    if (!file.existsSync()) await file.writeAsBytes(bytes);
    _covers
      ..removeWhere((cover) => cover.path == file.path)
      ..add(file);
    while (_covers.length > _keptCovers) {
      final old = _covers.removeAt(0);
      if (old.existsSync()) await old.delete();
    }
    return file;
  }

  @override
  Future<void> dispose() async => _stopTimer?.cancel();
}

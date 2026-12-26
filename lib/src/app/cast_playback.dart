import "dart:async";
import "dart:typed_data";

import "package:amped_media_source/amped_media_source.dart";
import "package:amped_video_cast/amped_video_cast.dart";

import "../player/player_state.dart";
import "fallback_cover.dart";

/// Hands what is playing to a cast device: finds an address the device can
/// fetch, and the picture that goes with it, and then plays it from where it
/// is. The controller does the casting; this is what the app asks of it.
class CastPlayback {
  CastPlayback({
    required this.player,
    required this.chromecast,
    required this._readCover,
    this._resolve = SourceLocation.resolve,
    this._readFallback = readFallbackCover,
  });

  final PlayerState player;
  final VideoCastController chromecast;

  /// The cover of a track, or the picture beside a video; null when none.
  final Future<Uint8List?> Function(String location) _readCover;

  /// The picture for what has none of its own.
  final Future<Uint8List?> Function() _readFallback;

  /// The address of a media server's track, by its signed address.
  final Future<String?> Function(String location) _resolve;

  /// The address a device fetches for [location]: a media server's track by
  /// its signed address, anything else as it is. `null` when none could be
  /// found.
  Future<String?> _locationFor(String location) async {
    if (SourceLocation.isSource(location)) {
      try {
        // A device cannot read a share, and must not be given its login.
        if (await SourceLocation.shareResolver?.call(location) != null) {
          return null;
        }
        return await _resolve(location);
      } on Object {
        return null;
      }
    }
    return location;
  }

  /// The picture that goes with [location] to a device: the cover of a track
  /// or the one beside a video, else a frame of the video playing, else the
  /// fallback cover.
  Future<Uint8List?> _pictureFor(String location) async {
    try {
      final cover = await _readCover(location);
      if (cover != null) return cover;
      // A frame is only worth it from where the video plays, not from the
      // first frame of a track that follows.
      if (player.videoPlaying && !chromecast.holding) {
        final frame = await player.video?.screenshot();
        if (frame != null) return frame;
      }
    } on Object {
      // Nothing of its own to show, then.
    }
    return _readFallback();
  }

  /// Plays what is playing on [target], from where it is.
  Future<void> castTo(CastTarget target) async {
    final entry = player.playlist.currentEntry;
    if (entry == null || !(player.playing || player.paused)) return;
    // A track the device can't play, or whose address is not found, ends the
    // cast, and plays here.
    final location = VideoCastController.canCast(entry.location)
        ? await _locationFor(entry.location)
        : null;
    // The track may have changed while its address was looked for.
    if (!identical(player.playlist.currentEntry, entry) ||
        !(player.playing || player.paused)) {
      return;
    }
    if (location == null) {
      chromecast.failed();
      // The player may still be starting the track, which it has to be done
      // with before the end of the cast brings it back here.
      if (chromecast.holding) {
        scheduleMicrotask(() => unawaited(chromecast.drop()));
      }
      return;
    }
    final picture = await _pictureFor(entry.location);
    if (!identical(player.playlist.currentEntry, entry)) return;
    // A station has no position to start from.
    final length = entry.duration ?? Duration.zero;
    await chromecast.cast(
      target,
      location,
      title: entry.playingTitle,
      picture: picture,
      from: length > Duration.zero
          ? Duration(seconds: player.elapsedSec)
          : Duration.zero,
      volume: player.volume / 255,
      paused: player.paused,
    );
  }
}

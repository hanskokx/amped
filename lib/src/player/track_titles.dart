import "package:amped_logging/amped_logging.dart";
import "package:amped_playlist/amped_playlist.dart";
import "package:flutter/foundation.dart";

import "audio_engine.dart";

/// The song title in the main window, and what a playing station says about
/// itself.
class TrackTitles {
  /// Names the current entry of [playlist], and gives it what the station
  /// tells in [streamInfo].
  TrackTitles({required this._playlist, required this._streamInfo}) {
    _streamInfo.addListener(_streamInfoChanged);
  }

  static const String _module = "TrackTitles";

  final Playlist _playlist;
  final ValueListenable<StreamInfo?> _streamInfo;

  /// The entry of the station whose song title is shown, if any.
  PlaylistEntry? _streamEntry;

  /// The app's version, shown after the program name; empty until read.
  String version = "";

  /// The program name and version, shown when there is no track.
  String get idleTitle => version.isEmpty ? "Amped" : "Amped $version";

  /// The song title shown in the main window: "N. Title (m:ss)" for the
  /// current entry, or [idleTitle] when the playlist is empty.
  String get title {
    final PlaylistEntry? entry = _playlist.currentEntry;
    if (entry == null) return idleTitle;
    final Duration? duration = entry.duration;
    final String shown = duration == null ? "" : " (${length(duration)})";
    return "${_playlist.current + 1}. ${entry.playingTitle}$shown";
  }

  /// [duration] as `m:ss`, or `h:mm:ss` from an hour up.
  static String length(Duration duration) {
    final int s = duration.inSeconds;
    final String ss = (s % 60).toString().padLeft(2, "0");
    if (s < 3600) return "${s ~/ 60}:$ss";
    return "${s ~/ 3600}:${(s ~/ 60 % 60).toString().padLeft(2, "0")}:$ss";
  }

  /// Shows what a playing station says about itself: its `StreamTitle` is
  /// the song title in the main window (the playlist keeps the entry's own
  /// title, the station's name), and its bitrate and sample rate light the
  /// kbps and kHz displays. The song title goes when the station stops.
  void _streamInfoChanged() {
    final StreamInfo? info = _streamInfo.value;
    final PlaylistEntry? entry = _playlist.currentEntry;
    final PlaylistEntry? playingEntry =
        info != null && entry != null && entry.location == info.location
        ? entry
        : null;
    final PlaylistEntry? previous = _streamEntry;
    if (previous != null && !identical(previous, playingEntry)) {
      _log("Taking back what the station said", "_streamInfoChanged");
      _playlist.clearStreamTitle(previous);
    }
    _streamEntry = playingEntry;
    if (info == null || playingEntry == null) return;
    if (!identical(previous, playingEntry)) {
      _log("Showing what the station says", "_streamInfoChanged");
    }
    _playlist.updateStreamEntry(
      playingEntry,
      title: info.title,
      bitrate: info.bitrate,
      sampleRate: info.sampleRate,
    );
  }

  void _log(@mustBeConst String message, String method) => Arcane.log(
    message,
    level: Level.debug,
    module: _module,
    method: method,
  );

  /// Stops following the station.
  void dispose() => _streamInfo.removeListener(_streamInfoChanged);
}

import "package:amped_downloads/amped_downloads.dart";
import "package:amped_logging/amped_logging.dart";
import "package:amped_playlist/amped_playlist.dart";

/// Settles what follows a track that could not be played: its downloaded copy,
/// a word with the user, or the track after it.
class UnplayableTracks {
  /// Looks after the entries of [playlist].
  UnplayableTracks({required this._playlist});

  static const String _module = "UnplayableTracks";

  final Playlist _playlist;

  /// The offline downloads, to fall back to a downloaded copy when a
  /// streamed track fails to play. Set by the app once the downloads exist;
  /// null until then, and then nothing falls back.
  DownloadService? downloads;

  /// Asked when [entry], the track at the index, can't be opened. Returns
  /// whether it dealt with that (asked for the permission to read it and
  /// tried again, or told the user it is missing), so playback stops where
  /// it is rather than skipping on to tracks that fail the same way.
  Future<bool> Function(PlaylistEntry entry, int index)? onUnreadable;

  /// The location whose stream failed and fell back to its downloaded copy
  /// once already, so a copy that will not play either does not send the
  /// track round in a circle.
  String? _fellBackTo;

  /// Whether [entry], which failed, is to be played again, from the copy of it
  /// that has been downloaded by now. True only once for it until [forget].
  bool shouldPlayDownload(PlaylistEntry entry) {
    if (_fellBackTo == entry.location ||
        downloads?.localPathOf(entry.location) == null) {
      return false;
    }
    _fellBackTo = entry.location;
    Arcane.log(
      "The stream failed; playing the downloaded copy instead",
      level: Level.info,
      module: _module,
      method: "shouldPlayDownload",
      metadata: {"location": Redaction.redact(entry.location)},
    );
    return true;
  }

  /// Starts over, as a track started or playback stopped.
  void forget() => _fellBackTo = null;

  /// Whether [onUnreadable] dealt with [entry], at [index]. Without one, nothing
  /// did.
  Future<bool> handled(PlaylistEntry entry, int index) async =>
      await onUnreadable?.call(entry, index) ?? false;

  /// Where [entry] is in the playlist now, or -1 when it was taken out.
  int placeOf(PlaylistEntry entry) =>
      _playlist.entries.indexWhere((other) => identical(other, entry));
}

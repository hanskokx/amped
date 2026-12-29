import "dart:async";
import "dart:io";

import "package:amped_l10n/amped_l10n.dart";
import "package:amped_library/amped_library.dart";
import "package:amped_playlist/amped_playlist.dart";
import "package:amped_tags/amped_tags.dart";
import "package:flutter/foundation.dart" show ValueNotifier;

import "../player/player_state.dart";

/// What the song title says besides the song: that the playlist is being
/// sorted, how the copy of a track on a network share is coming along, and
/// why macOS won't play a track: Speex, or a folder it keeps Amped out of.
/// Each notice
/// takes the title only when no control is showing text of its own, and
/// gives it back when it ends.
class SongTitleNotices {
  SongTitleNotices({
    required this.player,
    required this.localizations,
    required this.title,
  });

  final PlayerState player;
  final AppLocalizations localizations;

  /// The text shown in place of the song's title; null for the title.
  final ValueNotifier<String?> title;

  static const _sortingDelay = Duration(milliseconds: 500);

  Timer? _sortingTimer;

  /// The sorting text put in [title], if any.
  String? _sortingNotice;

  /// The buffering text put in [title], if any.
  String? _bufferingNotice;

  /// How long [show] shows its text.
  static const _shownFor = Duration(seconds: 4);

  Timer? _shownTimer;

  /// Shows [text] for a few seconds, in place of any other notice.
  void show(String text) {
    _shownTimer?.cancel();
    title.value = text;
    _shownTimer = Timer(_shownFor, () {
      if (title.value == text) title.value = null;
    });
  }

  /// The playlist changed: shows "Sorting playlist..." (with tag-reading
  /// progress) once a sort has run for a moment, until it ends.
  void playlistChanged() {
    final playlist = player.playlist;
    if (playlist.sorting) {
      _sortingTimer ??= Timer(_sortingDelay, _showSorting);
      if (!_sortingTimer!.isActive) _showSorting();
    } else if (_sortingTimer != null) {
      _sortingTimer!.cancel();
      _sortingTimer = null;
      if (title.value == _sortingNotice) title.value = null;
      _sortingNotice = null;
    }
  }

  void _showSorting() {
    final playlist = player.playlist;
    if (!playlist.sorting) return;
    final progress = playlist.sortTagProgress;
    final text = progress == null
        ? localizations.sortingPlaylist
        : localizations.sortingReadingTags(progress.done, progress.total);
    // Don't take the title from a control that is showing its own text.
    final current = title.value;
    if (current != null && current != _sortingNotice) return;
    _sortingNotice = text;
    title.value = text;
  }

  /// Shows how the copy of a track on a network share is coming along, or
  /// that a track that is not on this machine is loading, until the track
  /// starts. The copy's progress says more, so it takes the title from the
  /// simple notice while it runs.
  void bufferingChanged() {
    final progress = player.buffering.value;
    if (progress == null && !player.streamLoading.value) {
      if (title.value == _bufferingNotice) title.value = null;
      _bufferingNotice = null;
      return;
    }
    final String text;
    if (progress == null) {
      text = localizations.buffering;
    } else {
      final percent = progress.percent;
      final remaining = progress.remainingText;
      text = percent != null && remaining != null
          ? localizations.remoteBuffering(
              percent,
              progress.speedText,
              progress.elapsedText,
              remaining,
            )
          : localizations.remoteBufferingUnknown(
              progress.receivedText,
              progress.speedText,
              progress.elapsedText,
            );
    }
    final current = title.value;
    if (current != null && current != _bufferingNotice) return;
    _bufferingNotice = text;
    title.value = text;
  }

  /// macOS: says why a track won't play, where that is known. Returns whether
  /// playback should stop there rather than go on to the next track.
  Future<bool> explainUnplayable(PlaylistEntry entry, int index) async {
    // Its media_kit build has no Speex decoder. The tracks after may play.
    if (!entry.isUrl && _isSpeex(entry.location)) {
      show(localizations.macSpeexUnsupported);
      return false;
    }
    return explainRefusedFolder(entry, index);
  }

  bool _isSpeex(String path) {
    final extension = Playlist.extensionOf(path);
    if (extension == "spx") return true;
    if (extension != "ogg" && extension != "oga") return false;
    return detectFormat(path) == TagFormat.oggSpeex;
  }

  /// macOS: a track that won't open may be in a folder (Documents, an
  /// external drive...) the user turned Amped away from when macOS asked.
  /// Says so in the song title, with where to change it, and stops there
  /// rather than going on to the tracks after, which fail the same way.
  /// Returns whether that was the trouble.
  Future<bool> explainRefusedFolder(PlaylistEntry entry, int index) async {
    if (entry.isUrl) return false;
    try {
      final file = await File(entry.location).open();
      await file.close();
      return false;
    } on FileSystemException catch (error) {
      // EPERM, or EACCES: the file is there and macOS won't allow it.
      final code = error.osError?.errorCode;
      if (code != 1 && code != 13) return false;
    } on Object {
      return false;
    }
    final folder = File(entry.location).parent.path.split("/").last;
    final text = localizations.macFolderAccessNeeded(folder);
    // Don't take the title from a control that is showing its own text.
    if (title.value != null) return true;
    title.value = text;
    Timer(const Duration(seconds: 10), () {
      if (title.value == text) title.value = null;
    });
    return true;
  }

  /// Stops waiting to show the sorting notice.
  void dispose() {
    _shownTimer?.cancel();
    _sortingTimer?.cancel();
  }
}

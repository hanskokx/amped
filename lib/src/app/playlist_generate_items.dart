import "package:amped_l10n/amped_l10n.dart";
import "package:amped_library/amped_library.dart";
import "package:amped_library_browser/amped_library_browser.dart";
import "package:amped_playlist/amped_playlist.dart";
import "package:window_dock/window_dock.dart" show NativeMenuItem;

/// The "Generate playlist" entry of the current playlist's menu, for the
/// [selected] entries of [playlist]. Enqueueing adds only what the playlist
/// does not have yet.
List<NativeMenuItem> playlistGenerateMenuItems(
  PlaylistGeneration generation,
  AppLocalizations localizations,
  Playlist playlist,
  List<PlaylistEntry> selected, {
  required Future<void> Function(List<String> paths, {required bool play}) open,
  required Future<void> Function(List<String> paths) save,
}) {
  final entries = {for (final entry in selected) entry.location: entry};
  return LibraryMenu.generateItems(
    localizations,
    generation,
    [...entries.keys],
    // A file in no library is matched by what the playlist read of it.
    tagsOf: (location) {
      final entry = entries[location];
      if (entry == null) return null;
      return TrackTags(
        location,
        artist: entry.artist,
        album: entry.album,
        title: entry.trackTitle,
        genres: entry.genres,
        duration: entry.duration,
      );
    },
    open: (generated, {required play}) async {
      if (play) return open(generated, play: true);
      final present = {for (final entry in playlist.entries) entry.location};
      final added = [
        for (final path in generated)
          if (!present.contains(path)) path,
      ];
      if (added.isNotEmpty) await open(added, play: false);
    },
    save: save,
  );
}

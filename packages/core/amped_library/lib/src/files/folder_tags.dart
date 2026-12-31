import "package:amped_media_source/amped_media_source.dart";

import "../classes/folder_kind.dart";
import "episode_names.dart";

final _separator = RegExp(r"[\\/]");

/// [tags] as the Media Library lists a file of a watched [folder] of [kind]:
/// what the file's tags don't say is taken from its name and the folders it
/// is in. [seasonLabel] names a season that has no folder of its own.
TrackTags folderTags(
  TrackTags tags, {
  required String folder,
  required FolderKind kind,
  required String Function(int season) seasonLabel,
}) {
  if (kind == FolderKind.mixed || kind == FolderKind.music) return tags;
  final parts = tags.path
      .substring(folder.length)
      .split(_separator)
      .where((part) => part.isNotEmpty)
      .toList();
  if (parts.isEmpty) return tags;
  final file = parts.removeLast();
  final dot = file.lastIndexOf(".");
  final stem = dot > 0 ? file.substring(0, dot) : file;
  final folderName = folder
      .split(_separator)
      .lastWhere(
        (part) => part.isNotEmpty,
        orElse: () => folder,
      );

  TrackTags named({
    String? artist,
    String? album,
    String? title,
    int? track,
    int? disc,
  }) => tags.renamed(
    artist: artist,
    album: album,
    title: title,
    trackNumber: track,
    discNumber: disc,
  );

  switch (kind) {
    case FolderKind.movies || FolderKind.videos:
      return named(title: tags.title ?? stem);
    case FolderKind.audiobooks || FolderKind.podcasts:
      final books = kind == FolderKind.audiobooks;
      return named(
        artist:
            tags.artist ??
            (books && parts.length > 1 ? parts[parts.length - 2] : null),
        // A book of one file at the top of the folder is named for itself.
        album: tags.album ?? parts.lastOrNull ?? (books ? stem : folderName),
        title: tags.title ?? stem,
        track: tags.trackNumber,
        disc: tags.discNumber,
      );
    case FolderKind.shows:
      // The deepest folder that names a season, and where it is.
      final at = parts.lastIndexWhere((part) => seasonOfFolder(part) != null);
      final folderSeason = at < 0 ? null : seasonOfFolder(parts[at]);
      final name = episodeName(stem, folderSeason: folderSeason?.season);
      final season = name.season ?? folderSeason?.season ?? 1;
      final show = parts.isNotEmpty && seasonOfFolder(parts.first) == null
          ? parts.first
          : folderSeason?.show ??
                (parts.isEmpty && name.before.isNotEmpty
                    ? name.before
                    : folderName);
      return named(
        artist: show,
        // A folder that also names the show is no name for its season.
        album: folderSeason != null && folderSeason.show == null
            ? parts[at]
            : seasonLabel(season),
        title: tags.title ?? (name.title.isEmpty ? stem : name.title),
        track: name.number ?? tags.trackNumber,
        disc: season,
      );
    case FolderKind.mixed || FolderKind.music:
      return tags;
  }
}

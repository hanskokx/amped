import "package:amped_media_source/amped_media_source.dart";

import "../classes/folder_kind.dart";

final _separator = RegExp(r"[\\/]");

/// A folder that holds one season, such as `Season 2`, `S02` or `Specials`.
final _seasonFolder = RegExp(
  r"^(?:(?:season|series|staffel|saison|temporada)[ ._-]*(\d+)|s(\d{1,2})|specials)$",
  caseSensitive: false,
);

/// `S02E05` or `2x05`, the season and the number of an episode.
final _episodeNumber = RegExp(
  r"(?:\bs(\d{1,2})[ ._-]?e(\d{1,3})|\b(\d{1,2})x(\d{2,3}))(?!\d)",
  caseSensitive: false,
);

final _punctuation = RegExp(r"^[ ._-]+|[ ._-]+$");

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
    case FolderKind.movies:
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
      final numbered = _episodeNumber.firstMatch(stem);
      final seasonFolder = parts.where(_seasonFolder.hasMatch).lastOrNull;
      final folderSeason = seasonFolder == null
          ? null
          : _seasonFolder.firstMatch(seasonFolder);
      final season =
          int.tryParse(numbered?.group(1) ?? numbered?.group(3) ?? "") ??
          (folderSeason == null
              ? 1
              : int.tryParse(
                      folderSeason.group(1) ?? folderSeason.group(2) ?? "",
                    ) ??
                    0);
      String clean(String text) => text.replaceAll(_punctuation, "");
      final before = numbered == null
          ? ""
          : clean(stem.substring(0, numbered.start)).replaceAll(
              RegExp(r"[._]"),
              " ",
            );
      final after = numbered == null ? "" : clean(stem.substring(numbered.end));
      final show = parts.isNotEmpty && !_seasonFolder.hasMatch(parts.first)
          ? parts.first
          : parts.isEmpty && before.isNotEmpty
          ? before
          : folderName;
      return named(
        artist: show,
        album: seasonFolder ?? seasonLabel(season),
        title: tags.title ?? (after.isEmpty ? stem : after),
        track:
            int.tryParse(numbered?.group(2) ?? numbered?.group(4) ?? "") ??
            tags.trackNumber,
        disc: season,
      );
    case FolderKind.mixed || FolderKind.music:
      return tags;
  }
}

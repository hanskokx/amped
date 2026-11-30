import "package:amped_media_source/amped_media_source.dart";

import "../library/library_sources.dart";
import "../library/media_library.dart";

/// How a source's tracks are drilled into on a phone: each key is a level of
/// groups above the tracks.
List<String? Function(TrackTags track)> libraryLevels(LibrarySource source) =>
    source.podcast
    // A podcast's episodes, or a book's parts.
    ? [(track) => track.album]
    : [(track) => track.artist, (track) => track.album];

/// The tracks of [tracks] under the groups picked so far: [picks] has the
/// name picked at each level, null for the tracks that have none.
List<TrackTags> pickedTracks(
  List<TrackTags> tracks,
  List<String? Function(TrackTags track)> levels,
  List<String?> picks,
) => [
  for (final track in tracks)
    if ([
      for (var i = 0; i < picks.length; i++)
        _name(levels[i](track)) == picks[i],
    ].every((same) => same))
      track,
];

String? _name(String? value) =>
    value == null || value.trim().isEmpty ? null : value;

/// The groups of [tracks] by [level], by name, each with its tracks in their
/// own order. The tracks without a name come last, under null.
List<(String?, List<TrackTags>)> trackGroups(
  List<TrackTags> tracks,
  String? Function(TrackTags track) level,
) {
  final groups = <String?, List<TrackTags>>{};
  for (final track in tracks) {
    (groups[_name(level(track))] ??= []).add(track);
  }
  final names = groups.keys.toList()
    ..sort((a, b) {
      if (a == null || b == null) return a == null ? (b == null ? 0 : 1) : -1;
      return a.toLowerCase().compareTo(b.toLowerCase());
    });
  return [for (final name in names) (name, groups[name]!)];
}

/// [tracks] as they are listed: a podcast's episodes with the newest first,
/// anything else as the library sorts it (a book's parts in order).
List<TrackTags> listedTracks(LibrarySource source, List<TrackTags> tracks) {
  if (!source.podcast || source.audiobooks) {
    return [...tracks]..sort(MediaLibrary.compareTracks);
  }
  final old = DateTime.fromMillisecondsSinceEpoch(0);
  return [...tracks]
    ..sort((a, b) => (b.published ?? old).compareTo(a.published ?? old));
}

/// What a track is listed as: its title, or without one its file's name.
String? trackName(TrackTags track) {
  final title = _name(track.title);
  if (title != null) return title;
  // An address on a server names nothing a person would know.
  if (track.path.contains("://")) return null;
  final name = track.path.split("/").last;
  final dot = name.lastIndexOf(".");
  return dot > 0 ? name.substring(0, dot) : name;
}

/// [tracks] with the best rated first; tracks rated alike keep their order.
List<TrackTags> bestRatedFirst(
  List<TrackTags> tracks,
  int Function(TrackTags track) ratingOf,
) {
  final indexed = [for (var i = 0; i < tracks.length; i++) (i, tracks[i])]
    ..sort((a, b) {
      final byRating = ratingOf(b.$2).compareTo(ratingOf(a.$2));
      return byRating != 0 ? byRating : a.$1.compareTo(b.$1);
    });
  return [for (final (_, track) in indexed) track];
}

/// The tracks that have every word of [query] in their title, artist or
/// album.
List<TrackTags> searchedTracks(List<TrackTags> tracks, String query) {
  final words = query
      .toLowerCase()
      .split(RegExp(r"\s+"))
      .where((word) => word.isNotEmpty);
  return [
    for (final track in tracks)
      if (words.every(
        "${trackName(track) ?? ""}\n${track.artist ?? ""}\n${track.album ?? ""}"
            .toLowerCase()
            .contains,
      ))
        track,
  ];
}

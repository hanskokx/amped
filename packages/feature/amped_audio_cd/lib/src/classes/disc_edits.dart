import "package:meta/meta.dart";

import "disc_metadata.dart";

/// What the user typed over a track: a null field was left alone.
@immutable
class TrackEdit {
  const TrackEdit({this.title, this.artist});

  final String? title;
  final String? artist;

  bool get isEmpty => title == null && artist == null;

  Map<String, Object?> toJson() => {
    if (title != null) "title": title,
    if (artist != null) "artist": artist,
  };

  factory TrackEdit.fromJson(Map<String, Object?> json) => TrackEdit(
    title: json["title"] as String?,
    artist: json["artist"] as String?,
  );

  @override
  bool operator ==(Object other) =>
      other is TrackEdit && other.title == title && other.artist == artist;

  @override
  int get hashCode => Object.hash(title, artist);
}

/// What the user set by hand for a disc, on top of what was found for it. A
/// field they set wins over a fetched one, however often the disc is looked up
/// again; a field they never touched follows what is found. Kept by the disc's
/// ID, so it is there when the disc is put back.
@immutable
class DiscEdits {
  const DiscEdits({
    this.album,
    this.artist,
    this.year,
    this.tracks = const {},
  });

  static const none = DiscEdits();

  final String? album;
  final String? artist;
  final int? year;

  /// The edited tracks, by track number.
  final Map<int, TrackEdit> tracks;

  bool get isEmpty =>
      album == null &&
      artist == null &&
      year == null &&
      tracks.values.every((edit) => edit.isEmpty);

  /// [found] with every edited field laid over it.
  DiscMetadata applyTo(DiscMetadata found) {
    if (isEmpty) return found;
    final numbers = {
      for (final track in found.tracks) track.number,
      for (final entry in tracks.entries)
        if (!entry.value.isEmpty) entry.key,
    }.toList()..sort();
    return DiscMetadata(
      source: found.source,
      album: album ?? found.album,
      artist: artist ?? found.artist,
      year: year ?? found.year,
      releaseId: found.releaseId,
      tracks: [
        for (final number in numbers)
          DiscTrackInfo(
            number: number,
            title: tracks[number]?.title ?? found.track(number)?.title,
            artist: tracks[number]?.artist ?? found.track(number)?.artist,
          ),
      ],
    );
  }

  /// These edits with [other]'s laid over them: what [other] sets wins, and
  /// what it leaves alone stays as it was.
  DiscEdits merge(DiscEdits other) => DiscEdits(
    album: other.album ?? album,
    artist: other.artist ?? artist,
    year: other.year ?? year,
    tracks: {
      for (final number in {...tracks.keys, ...other.tracks.keys})
        number: TrackEdit(
          title: other.tracks[number]?.title ?? tracks[number]?.title,
          artist: other.tracks[number]?.artist ?? tracks[number]?.artist,
        ),
    },
  );

  Map<String, Object?> toJson() => {
    if (album != null) "album": album,
    if (artist != null) "artist": artist,
    if (year != null) "year": year,
    "tracks": {
      for (final entry in tracks.entries)
        if (!entry.value.isEmpty) "${entry.key}": entry.value.toJson(),
    },
  };

  factory DiscEdits.fromJson(Map<String, Object?> json) => DiscEdits(
    album: json["album"] as String?,
    artist: json["artist"] as String?,
    year: json["year"] as int?,
    tracks: {
      for (final entry
          in (json["tracks"] as Map<String, Object?>? ?? const {}).entries)
        int.parse(entry.key): TrackEdit.fromJson(
          entry.value! as Map<String, Object?>,
        ),
    },
  );

  @override
  bool operator ==(Object other) =>
      other is DiscEdits &&
      other.album == album &&
      other.artist == artist &&
      other.year == year &&
      _sameTracks(other.tracks);

  bool _sameTracks(Map<int, TrackEdit> other) =>
      other.length == tracks.length &&
      tracks.entries.every((e) => other[e.key] == e.value);

  @override
  int get hashCode => Object.hash(album, artist, year, tracks.length);
}

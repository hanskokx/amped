import "dart:typed_data";

import "package:amped_disc/amped_disc.dart";
import "package:meta/meta.dart";

import "disc_metadata.dart";

/// An audio CD in a drive, with what is known of it.
@immutable
class AudioDisc {
  const AudioDisc({
    required this.disc,
    required this.sourceId,
    required this.metadata,
    this.cover,
    this.only,
  });

  final InsertedDisc disc;

  /// Names the disc's source in the library and its tracks' locations.
  final String sourceId;
  final DiscMetadata metadata;

  /// The front cover, once it was found.
  final Uint8List? cover;

  /// The tracks to work on, or null for all of them: a rip of one track of a
  /// disc is a rip of [AudioDisc.limitedTo] that track.
  final Set<int>? only;

  /// This disc, set to work on only the tracks [numbers].
  AudioDisc limitedTo(Set<int> numbers) => AudioDisc(
    disc: disc,
    sourceId: sourceId,
    metadata: metadata,
    cover: cover,
    only: numbers,
  );

  AudioToc get toc => disc.audio!;

  /// The disc's tracks as the table of contents lists them, or those of
  /// [only].
  Iterable<int> get trackNumbers => [
    for (final t in toc.tracks)
      if (only?.contains(t.number) ?? true) t.number,
  ];
}

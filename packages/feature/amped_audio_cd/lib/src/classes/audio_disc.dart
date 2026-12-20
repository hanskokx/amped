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
  });

  final InsertedDisc disc;

  /// Names the disc's source in the library and its tracks' locations.
  final String sourceId;
  final DiscMetadata metadata;

  /// The front cover, once it was found.
  final Uint8List? cover;

  AudioToc get toc => disc.audio!;

  /// The disc's tracks as the table of contents lists them.
  Iterable<int> get trackNumbers => [for (final t in toc.tracks) t.number];
}

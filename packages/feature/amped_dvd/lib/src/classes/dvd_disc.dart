import "dart:typed_data";

import "package:amped_disc/amped_disc.dart";
import "package:meta/meta.dart";

import "movie_match.dart";

/// How sure Amped is of the film a disc holds.
enum DvdFilmKnown {
  /// Nothing is known but the volume label.
  no,

  /// A search found exactly one film with the label's title.
  found,

  /// The user chose the film or typed the name.
  chosen,
}

/// A video DVD in the drive as the library shows it.
@immutable
class DvdDisc {
  const DvdDisc({
    required this.disc,
    required this.sourceId,
    required this.title,
    required this.known,
    this.film,
    this.cover,
    this.candidates = const [],
  });

  final InsertedDisc disc;
  final String sourceId;

  /// What the disc is called: the film's title, what the user typed, or the
  /// volume label.
  final String title;

  final DvdFilmKnown known;

  /// The film, when one is chosen or was found.
  final MovieMatch? film;
  final Uint8List? cover;

  /// The films the label's title could be, when the search found several.
  final List<MovieMatch> candidates;

  VideoDvd get dvd => disc.video!;

  /// Whether the main title cannot be played because the disc is scrambled.
  bool get protected => dvd.mainTitle?.encrypted ?? false;
}

import "dart:convert";
import "dart:typed_data";

import "package:meta/meta.dart";

/// What the disc itself says about its album and tracks: CD-TEXT, the titles
/// and artists some audio CDs carry in the lead-in.
@immutable
class CdText {
  const CdText({this.album, this.artist, this.tracks = const {}});

  /// The title of the album, or null.
  final String? album;

  /// The artist of the album, or null.
  final String? artist;

  /// The title and artist of each track by number; either may be missing.
  final Map<int, ({String? title, String? artist})> tracks;

  bool get isEmpty => album == null && artist == null && tracks.isEmpty;

  /// The pack type of a title.
  static const _title = 0x80;

  /// The pack type of a performer.
  static const _performer = 0x81;

  /// The size of one pack.
  static const packSize = 18;

  /// Reads the packs of CD-TEXT in [bytes]: 18 bytes each, one after another,
  /// as a drive gives them after its 4-byte header (which is not in
  /// [bytes]). Only the first block's titles and performers are read.
  factory CdText.parse(Uint8List bytes) {
    final titles = <int, String>{};
    final performers = <int, String>{};
    // A pack carries 12 bytes of a run of null-ended strings, one for each
    // track from the number in the pack that started it, and a string may
    // run over into the next pack.
    for (final type in const [_title, _performer]) {
      final into = type == _title ? titles : performers;
      var current = <int>[];
      int? number;
      for (var at = 0; at + packSize <= bytes.length; at += packSize) {
        if (bytes[at] != type) continue;
        // The block number, and that the text is of two bytes a character,
        // which is not read.
        final flags = bytes[at + 3];
        if ((flags >> 4) & 0x7 != 0 || flags & 0x80 != 0) continue;
        number ??= bytes[at + 1] & 0x7f;
        for (var i = 4; i < 16; i++) {
          final byte = bytes[at + i];
          if (byte == 0) {
            final raw = latin1.decode(current);
            final text = raw == "\t" ? raw : raw.trim();
            if (text.isNotEmpty && number! <= 99) into[number] = text;
            current = <int>[];
            number = number! + 1;
          } else {
            current.add(byte);
          }
        }
      }
    }
    // A tab in place of a text means "same as the one before".
    for (final into in [titles, performers]) {
      for (final entry in into.entries.toList()) {
        if (entry.value == "\t") {
          final before = into[entry.key - 1];
          if (before == null) {
            into.remove(entry.key);
          } else {
            into[entry.key] = before;
          }
        }
      }
    }
    final numbers = {...titles.keys, ...performers.keys}..remove(0);
    return CdText(
      album: titles[0],
      artist: performers[0],
      tracks: {
        for (final n in numbers.toList()..sort())
          n: (title: titles[n], artist: performers[n]),
      },
    );
  }
}

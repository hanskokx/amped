import "dart:convert";

import "package:crypto/crypto.dart";
import "package:meta/meta.dart";

/// How many sectors one second of audio takes.
const framesPerSecond = 75;

/// The bytes of one sector of CD audio: 588 stereo samples of 16 bits.
const audioSectorBytes = 2352;

/// The two seconds of silence every disc has before its first track, which
/// disc IDs count in the offsets.
const leadInFrames = 150;

/// Where one audio track starts.
@immutable
class AudioTocTrack {
  const AudioTocTrack({required this.number, required this.startFrame});

  /// 1-based, as printed on the disc.
  final int number;

  /// The first sector of the track, counted from the start of the disc's
  /// audio (the first track of a plain disc starts at 0).
  final int startFrame;
}

/// The table of contents of an audio disc: the start of each audio track and
/// the end of the last one.
@immutable
class AudioToc {
  AudioToc({required List<AudioTocTrack> tracks, required this.leadOutFrame})
    : tracks = List.unmodifiable(tracks);

  /// The audio tracks in order, never empty.
  final List<AudioTocTrack> tracks;

  /// The sector after the last audio track, on the same scale as the starts.
  final int leadOutFrame;

  int get firstTrack => tracks.first.number;
  int get lastTrack => tracks.last.number;

  /// How long track [number] is in sectors, or null when the disc has no
  /// such track.
  int? framesOf(int number) {
    final index = tracks.indexWhere((track) => track.number == number);
    if (index < 0) return null;
    final end = index + 1 < tracks.length
        ? tracks[index + 1].startFrame
        : leadOutFrame;
    return end - tracks[index].startFrame;
  }

  /// How long track [number] plays, or null when the disc has no such track.
  Duration? lengthOf(int number) {
    final frames = framesOf(number);
    if (frames == null) return null;
    return Duration(microseconds: frames * 1000000 ~/ framesPerSecond);
  }

  /// The disc's [MusicBrainz disc ID](https://musicbrainz.org/doc/Disc_ID_Calculation):
  /// the base64 of the SHA-1 of the first and last track and the hundred
  /// offsets (the lead-out, then each track, then zeros), in the alphabet
  /// that is safe in a URL.
  String get musicBrainzDiscId {
    final offsets = List<int>.filled(100, 0);
    offsets[0] = leadOutFrame + leadInFrames;
    for (final track in tracks) {
      offsets[track.number] = track.startFrame + leadInFrames;
    }
    final text = StringBuffer()
      ..write(_hex(firstTrack, 2))
      ..write(_hex(lastTrack, 2));
    for (final offset in offsets) {
      text.write(_hex(offset, 8));
    }
    final digest = sha1.convert(ascii.encode(text.toString()));
    return base64
        .encode(digest.bytes)
        .replaceAll("+", ".")
        .replaceAll("/", "_")
        .replaceAll("=", "-");
  }

  /// The table of contents as MusicBrainz takes it in a lookup: the first
  /// track, the last, the lead-out and the start of each track, joined by
  /// `+`.
  String get musicBrainzToc => [
    firstTrack,
    lastTrack,
    leadOutFrame + leadInFrames,
    for (final track in tracks) track.startFrame + leadInFrames,
  ].join("+");

  static String _hex(int value, int width) =>
      value.toRadixString(16).toUpperCase().padLeft(width, "0");
}

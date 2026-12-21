import "package:meta/meta.dart";

/// One title of a video DVD: a title set (`VTS_nn`), which holds a feature
/// film, an extra or a menu's worth of clips.
@immutable
class DvdTitle {
  const DvdTitle({
    required this.number,
    required this.vobs,
    required this.duration,
    this.chapters = 0,
    this.encrypted = false,
  });

  /// The title set's number, from 1.
  final int number;

  /// The paths of the title set's video files in playing order
  /// (`VTS_nn_1.VOB` and on; the menu `VTS_nn_0.VOB` is not among them).
  final List<String> vobs;

  /// How long the title's longest program chain plays, as its IFO says.
  final Duration duration;

  /// How many chapters (programs) that chain has.
  final int chapters;

  /// Whether the video is scrambled (CSS), so that the files hold nothing
  /// a player can read without the disc's keys.
  final bool encrypted;

  @override
  bool operator ==(Object other) =>
      other is DvdTitle &&
      other.number == number &&
      other.duration == duration &&
      other.encrypted == encrypted &&
      other.vobs.length == vobs.length;

  @override
  int get hashCode => Object.hash(number, duration, encrypted, vobs.length);
}

/// What a video DVD holds, read from its `VIDEO_TS` folder.
@immutable
class VideoDvd {
  const VideoDvd({required this.id, required this.titles});

  /// A name for this disc that is the same every time it is put in: the
  /// start of a SHA-1 over its IFO files.
  final String id;

  /// The titles that have video, in title set order.
  final List<DvdTitle> titles;

  /// The longest title: the feature film of most discs, or null when the disc
  /// has no title.
  DvdTitle? get mainTitle {
    DvdTitle? main;
    for (final title in titles) {
      if (main == null || title.duration > main.duration) main = title;
    }
    return main;
  }

  /// The title numbered [number], or null.
  DvdTitle? title(int number) {
    for (final title in titles) {
      if (title.number == number) return title;
    }
    return null;
  }

  @override
  bool operator ==(Object other) =>
      other is VideoDvd &&
      other.id == id &&
      other.titles.length == titles.length;

  @override
  int get hashCode => Object.hash(id, titles.length);
}

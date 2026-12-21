import "package:meta/meta.dart";

import "audio_toc.dart";
import "cd_text.dart";
import "video_dvd.dart";

/// A disc in a drive, mounted by the system.
@immutable
class InsertedDisc {
  const InsertedDisc({
    required this.mountPath,
    required this.volumeName,
    this.audio,
    this.text,
    this.video,
  });

  /// The folder the system mounted the disc at. Names the disc while it is
  /// in the drive.
  final String mountPath;

  /// What the system calls the volume: the disc's own title when it has one.
  final String volumeName;

  /// The table of contents when this is an audio CD, null for any other
  /// disc (a data disc, a video DVD).
  final AudioToc? audio;

  /// What the disc says about itself (CD-TEXT), where the system can read
  /// it and the disc has it.
  final CdText? text;

  /// What a video DVD holds, null for any other disc.
  final VideoDvd? video;

  @override
  bool operator ==(Object other) =>
      other is InsertedDisc && other.mountPath == mountPath;

  @override
  int get hashCode => mountPath.hashCode;
}

import "package:meta/meta.dart";

import "audio_toc.dart";

/// A disc in a drive, mounted by the system.
@immutable
class InsertedDisc {
  const InsertedDisc({
    required this.mountPath,
    required this.volumeName,
    this.audio,
  });

  /// The folder the system mounted the disc at. Names the disc while it is
  /// in the drive.
  final String mountPath;

  /// What the system calls the volume: the disc's own title when it has one.
  final String volumeName;

  /// The table of contents when this is an audio CD, null for any other
  /// disc (a data disc, a video DVD).
  final AudioToc? audio;

  @override
  bool operator ==(Object other) =>
      other is InsertedDisc && other.mountPath == mountPath;

  @override
  int get hashCode => mountPath.hashCode;
}

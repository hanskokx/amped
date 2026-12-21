import "package:meta/meta.dart";

import "audio_toc.dart";
import "cd_text.dart";

/// A disc in a drive, mounted by the system.
@immutable
class InsertedDisc {
  const InsertedDisc({
    required this.mountPath,
    required this.volumeName,
    this.audio,
    this.text,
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

  /// Whether [requested], as the system hands it to a program that handles
  /// discs, names this disc: its mount folder (`/Volumes/Album`, also as a
  /// `file:` address), its drive letter (`E:\`) or its device (`/dev/sr0`,
  /// or the `cdda://sr0/` address a Linux desktop opens an audio CD with).
  bool isAt(String requested) {
    final wanted = _canonical(requested);
    return wanted != null && wanted == _canonical(mountPath);
  }

  static String? _canonical(String text) {
    var path = text.trim();
    if (path.isEmpty) return null;
    final uri = Uri.tryParse(path);
    if (uri != null && uri.scheme == "cdda") {
      final device = uri.host.isNotEmpty ? uri.host : uri.path.split("/").last;
      return device.isEmpty ? null : "/dev/$device";
    }
    if (uri != null && uri.scheme == "file") path = uri.toFilePath();
    // A drive: `E:`, `E:\`, `\\.\E:`.
    final drive = RegExp(r"^(?:\\\\\.\\)?([A-Za-z]):[\\/]*$").firstMatch(path);
    if (drive != null) return "${drive.group(1)!.toUpperCase()}:";
    while (path.length > 1 && (path.endsWith("/") || path.endsWith("\\"))) {
      path = path.substring(0, path.length - 1);
    }
    return path;
  }

  @override
  bool operator ==(Object other) =>
      other is InsertedDisc && other.mountPath == mountPath;

  @override
  int get hashCode => mountPath.hashCode;
}

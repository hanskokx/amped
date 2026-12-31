import "dart:io";
import "dart:typed_data";

/// Frames of videos, read from the videos themselves by the phone and kept
/// on disk, so a video without a poster still has a cover in the library
/// without its video being decoded again for every cover drawn.
class VideoThumbnails {
  VideoThumbnails({
    required this._folder,
    required this._readFrame,
  });

  /// Where the frames are kept.
  final Future<String> Function() _folder;

  /// Reads a frame of the video at [address] from the phone.
  final Future<Uint8List?> Function(String address) _readFrame;

  /// The frame of the video at [location]: the one kept on disk when the
  /// video has not changed since, and one read from the phone otherwise.
  /// Null when no frame could be read.
  Future<Uint8List?> frameOf(String location) async {
    // An Android content address carries the file name after a `#`; the
    // phone reads the video from the address before it.
    final address = location.startsWith("content://")
        ? location.split("#").first
        : location;
    final hash = _hash(address);
    final name = "$hash-${_stamp(address)}.jpg";
    try {
      final directory = Directory(await _folder());
      final cached = File("${directory.path}/$name");
      if (await cached.exists()) {
        final bytes = await cached.readAsBytes();
        if (bytes.isNotEmpty) return bytes;
      }
      final frame = await _readFrame(address);
      if (frame == null) return null;
      await directory.create(recursive: true);
      await cached.writeAsBytes(frame);
      await _dropOldFrames(directory, hash, cached);
      return frame;
    } on FileSystemException {
      // The folder is gone or the disk is full: the video still plays,
      // it just has no thumbnail for now.
      return null;
    }
  }

  /// When the video at [address] last changed, in milliseconds; zero for a
  /// content address, which has no date the app can read.
  int _stamp(String address) {
    if (address.startsWith("content://")) return 0;
    try {
      return File(address).lastModifiedSync().millisecondsSinceEpoch;
    } on FileSystemException {
      return 0;
    }
  }

  /// Removes the frames of the same video that [keep] is not, as they are
  /// of a video that has changed since.
  Future<void> _dropOldFrames(
    Directory directory,
    String hash,
    File keep,
  ) async {
    for (final entity in await directory.list().toList()) {
      if (entity is! File) continue;
      if (entity.path == keep.path) continue;
      if (!entity.uri.pathSegments.last.startsWith("$hash-")) continue;
      try {
        await entity.delete();
      } on FileSystemException {
        // Gone already, or out of reach.
      }
    }
  }

  /// A short stable name for [text], for the cache's file names: the FNV-1a
  /// hash of its characters. It stays the same between runs and holds no
  /// character the file system refuses.
  String _hash(String text) {
    var hash = 0xcbf29ce484222325;
    for (final unit in text.codeUnits) {
      hash = (hash ^ unit) * 0x100000001b3;
    }
    return hash.toUnsigned(64).toRadixString(16).padLeft(16, "0");
  }
}

import "dart:async";
import "dart:io";
import "dart:typed_data";

import "disc_audio_reader.dart";
import "pcm_audio.dart";

/// The track a drive could not read, or a file that is not CD audio.
class DiscReadException implements Exception {
  const DiscReadException(this.message, {this.cause});

  final String message;
  final Object? cause;

  @override
  String toString() => "DiscReadException: $message";
}

/// One track of an audio CD as macOS shows it: an AIFF file of 16-bit
/// stereo samples at 44.1 kHz, big-endian.
class AiffTrack implements TrackPcm {
  const AiffTrack._(this.file, this._dataStart, this.dataLength);

  final File file;
  final int _dataStart;

  @override
  final int dataLength;

  /// Reads the header of [file]. Throws a [DiscReadException] when it is not
  /// AIFF audio in the CD's format or cannot be read.
  static Future<AiffTrack> open(File file) async {
    final RandomAccessFile reader;
    try {
      reader = await file.open();
    } on FileSystemException catch (error) {
      throw DiscReadException("Could not open the track", cause: error);
    }
    try {
      final form = await reader.read(12);
      if (form.length < 12 ||
          String.fromCharCodes(form, 0, 4) != "FORM" ||
          (String.fromCharCodes(form, 8, 12) != "AIFF")) {
        throw const DiscReadException("The track is not an AIFF file");
      }
      var position = 12;
      var formatChecked = false;
      while (true) {
        await reader.setPosition(position);
        final header = await reader.read(8);
        if (header.length < 8) {
          throw const DiscReadException("The track has no audio");
        }
        final name = String.fromCharCodes(header, 0, 4);
        final size = ByteData.sublistView(header).getUint32(4);
        if (name == "COMM") {
          final comm = await reader.read(8);
          final data = ByteData.sublistView(comm);
          if (comm.length < 8 ||
              data.getUint16(0) != cdChannels ||
              data.getUint16(6) != cdBitsPerSample) {
            throw const DiscReadException("The track is not CD audio");
          }
          formatChecked = true;
        } else if (name == "SSND") {
          if (!formatChecked) {
            throw const DiscReadException("The track is not CD audio");
          }
          final ssnd = await reader.read(8);
          if (ssnd.length < 8) {
            throw const DiscReadException("The track has no audio");
          }
          final offset = ByteData.sublistView(ssnd).getUint32(0);
          final start = position + 8 + 8 + offset;
          final length = size - 8 - offset;
          final available = await reader.length() - start;
          return AiffTrack._(
            file,
            start,
            // A drive that gave up leaves a file shorter than it says.
            length > available ? available : length,
          );
        }
        // Chunks are padded to an even size.
        position += 8 + size + (size.isOdd ? 1 : 0);
      }
    } on FileSystemException catch (error) {
      throw DiscReadException("Could not read the track", cause: error);
    } finally {
      await reader.close();
    }
  }

  /// The samples as little-endian PCM, ready for a WAV file or an encoder.
  /// Fails with a [DiscReadException] where the disc cannot be read (a
  /// scratch).
  @override
  Stream<Uint8List> readPcm() async* {
    try {
      var carry = -1;
      await for (final chunk in file.openRead(
        _dataStart,
        _dataStart + dataLength,
      )) {
        // Samples are two bytes; a chunk may end between them.
        var data = chunk is Uint8List ? chunk : Uint8List.fromList(chunk);
        if (carry >= 0 && data.isNotEmpty) {
          data = Uint8List.fromList([carry, ...data]);
          carry = -1;
        }
        final even = data.length - data.length % 2;
        if (even < data.length) carry = data.last;
        final swapped = Uint8List(even);
        for (var i = 0; i < even; i += 2) {
          swapped[i] = data[i + 1];
          swapped[i + 1] = data[i];
        }
        if (swapped.isNotEmpty) yield swapped;
      }
    } on FileSystemException catch (error) {
      throw DiscReadException("Could not read the track", cause: error);
    }
  }
}

/// The file of track [number] among the files of the mounted audio CD at
/// [mountPath] (`1 Audio Track.aiff`), or null when there is none.
Future<File?> macTrackFile(String mountPath, int number) async {
  final name = RegExp("^$number\\s.*\\.aiff?\$", caseSensitive: false);
  try {
    await for (final entry in Directory(mountPath).list(followLinks: false)) {
      if (entry is File && name.hasMatch(entry.uri.pathSegments.last)) {
        return entry;
      }
    }
  } on FileSystemException {
    return null;
  }
  return null;
}

import "dart:io";
import "dart:typed_data";

import "audiobook_info.dart";
import "tag_bytes.dart";

/// The chapters of the MP4 in [raf]: its QuickTime chapter track, else its
/// Nero chapter list (`chpl`). Empty when it has none, or they are damaged.
List<Chapter> readMp4Chapters(RandomAccessFile raf) {
  try {
    final length = raf.lengthSync();
    final moov = _find(raf, (start: 0, end: length), "moov");
    if (moov == null) return const [];
    final track = _trackChapters(raf, moov);
    if (track.isNotEmpty) return track;
    final udta = _find(raf, moov, "udta");
    final chpl = udta == null ? null : _find(raf, udta, "chpl");
    return chpl == null ? const [] : _neroChapters(_read(raf, chpl));
  } on RangeError {
    return const [];
  } on FileSystemException {
    return const [];
  }
}

/// The most chapters, and the largest table, read: more is damage.
const int _maxChapters = 10000;
const int _maxTable = 16 * 1024 * 1024;

typedef _Span = ({int start, int end});

/// The boxes in [span], by name.
List<(String, _Span)> _boxes(RandomAccessFile raf, _Span span) {
  final boxes = <(String, _Span)>[];
  var at = span.start;
  while (at + 8 <= span.end && boxes.length < _maxChapters) {
    final head = readAt(raf, at, 16);
    if (head.length < 8) break;
    var size = u32be(head, 0);
    var headSize = 8;
    if (size == 1) {
      if (head.length < 16) break;
      size = u32be(head, 8) * 0x100000000 + u32be(head, 12);
      headSize = 16;
    } else if (size == 0) {
      size = span.end - at;
    }
    if (size < headSize || size > span.end - at) break;
    boxes.add((
      String.fromCharCodes(head, 4, 8),
      (start: at + headSize, end: at + size),
    ));
    at += size;
  }
  return boxes;
}

/// The payload of the box at the end of [path] (names inside one another).
_Span? _find(RandomAccessFile raf, _Span span, String path) {
  var found = span;
  for (final name in path.split("/")) {
    final next = _boxes(raf, found).where((box) => box.$1 == name).firstOrNull;
    if (next == null) return null;
    found = next.$2;
  }
  return found;
}

Uint8List _read(RandomAccessFile raf, _Span span) {
  final length = span.end - span.start;
  return length > _maxTable ? Uint8List(0) : readAt(raf, span.start, length);
}

List<Chapter> _trackChapters(RandomAccessFile raf, _Span moov) {
  final tracks = <int, _Span>{};
  final chapterIds = <int>[];
  for (final (name, track) in _boxes(raf, moov)) {
    if (name != "trak") continue;
    final tkhd = _find(raf, track, "tkhd");
    if (tkhd != null) {
      final head = _read(raf, tkhd);
      // Version 1 has 64-bit times before the track's number.
      final at = head.isNotEmpty && head[0] == 1 ? 20 : 12;
      if (head.length >= at + 4) tracks[u32be(head, at)] = track;
    }
    final chap = _find(raf, track, "tref/chap");
    if (chap != null) {
      final ids = _read(raf, chap);
      for (var o = 0; o + 4 <= ids.length; o += 4) {
        chapterIds.add(u32be(ids, o));
      }
    }
  }
  for (final id in chapterIds) {
    final track = tracks[id];
    if (track == null) continue;
    final chapters = _textSamples(raf, track);
    if (chapters.isNotEmpty) return chapters;
  }
  return const [];
}

/// The samples of a text [track], each with the time it starts.
List<Chapter> _textSamples(RandomAccessFile raf, _Span track) {
  final mdhd = _find(raf, track, "mdia/mdhd");
  final stbl = _find(raf, track, "mdia/minf/stbl");
  if (mdhd == null || stbl == null) return const [];
  Uint8List table(String name) {
    final span = _find(raf, stbl, name);
    return span == null ? Uint8List(0) : _read(raf, span);
  }

  final head = _read(raf, mdhd);
  final scale = u32be(head, head[0] == 1 ? 20 : 12);
  if (scale == 0) return const [];

  final stsz = table("stsz");
  final same = u32be(stsz, 4);
  final count = u32be(stsz, 8);
  if (count > _maxChapters) return const [];
  final sizes = [
    for (var i = 0; i < count; i++) same != 0 ? same : u32be(stsz, 12 + i * 4),
  ];

  final starts = <int>[];
  final stts = table("stts");
  var time = 0;
  for (var i = 0; i < u32be(stts, 4) && starts.length < count; i++) {
    final samples = u32be(stts, 8 + i * 8);
    final delta = u32be(stts, 12 + i * 8);
    for (var j = 0; j < samples && starts.length < count; j++) {
      starts.add(time);
      time += delta;
    }
  }

  final wide = _find(raf, stbl, "co64") != null;
  final co = table(wide ? "co64" : "stco");
  final chunkCount = u32be(co, 4);
  if (chunkCount > _maxChapters) return const [];
  int chunk(int i) => wide
      ? u32be(co, 8 + i * 8) * 0x100000000 + u32be(co, 12 + i * 8)
      : u32be(co, 8 + i * 4);

  final stsc = table("stsc");
  final runs = u32be(stsc, 4);
  if (runs > _maxChapters) return const [];

  final chapters = <Chapter>[];
  var sample = 0;
  var run = 0;
  for (var i = 0; i < chunkCount && sample < count; i++) {
    while (run + 1 < runs && u32be(stsc, 8 + (run + 1) * 12) <= i + 1) {
      run++;
    }
    var at = chunk(i);
    final inChunk = u32be(stsc, 12 + run * 12);
    for (var j = 0; j < inChunk && sample < count; j++, sample++) {
      final data = readAt(raf, at, sizes[sample].clamp(0, 2048));
      at += sizes[sample];
      if (data.length < 2 || sample >= starts.length) continue;
      final length = u16be(data, 0).clamp(0, data.length - 2);
      chapters.add(
        Chapter(
          start: Duration(milliseconds: starts[sample] * 1000 ~/ scale),
          title: _chapterText(Uint8List.sublistView(data, 2, 2 + length)),
        ),
      );
    }
  }
  return chapters;
}

/// UTF-8, or UTF-16 when it starts with a byte order mark.
String _chapterText(Uint8List bytes) {
  if (bytes.length >= 2 &&
      (bytes[0] == 0xfe && bytes[1] == 0xff ||
          bytes[0] == 0xff && bytes[1] == 0xfe)) {
    final big = bytes[0] == 0xfe;
    return trimNuls(
      String.fromCharCodes([
        for (var i = 2; i + 1 < bytes.length; i += 2)
          big ? bytes[i] << 8 | bytes[i + 1] : bytes[i + 1] << 8 | bytes[i],
      ]),
    );
  }
  return trimNuls(decodeText(bytes));
}

List<Chapter> _neroChapters(Uint8List data) {
  // Version and flags, then in version 1 four unused bytes.
  var at = data[0] == 1 ? 8 : 4;
  final count = data[at++];
  final chapters = <Chapter>[];
  for (var i = 0; i < count && at + 9 <= data.length; i++) {
    final start = u32be(data, at) * 0x100000000 + u32be(data, at + 4);
    final length = data[at + 8];
    at += 9;
    if (at + length > data.length) break;
    chapters.add(
      Chapter(
        start: Duration(microseconds: start ~/ 10),
        title: decodeText(Uint8List.sublistView(data, at, at + length)),
      ),
    );
    at += length;
  }
  return chapters;
}

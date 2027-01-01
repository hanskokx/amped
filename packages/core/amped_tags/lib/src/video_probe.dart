import "dart:io";
import "dart:typed_data";

import "tag_bytes.dart";

/// A video's picture size, in pixels.
typedef VideoSize = ({int width, int height});

/// What a video container itself says of its video: its length and picture
/// size. A field is null when the file says nothing, or says something that
/// cannot be true.
typedef VideoProbe = ({Duration? length, VideoSize? size});

/// The length and picture size of the MP4 in [raf]: its `moov/mvhd`, and the
/// `tkhd` of the track whose handler is `vide`.
VideoProbe probeMp4(RandomAccessFile raf) {
  try {
    final moov = _find(raf, (start: 0, end: raf.lengthSync()), "moov");
    if (moov == null) return (length: null, size: null);
    Duration? length;
    final mvhd = _find(raf, moov, "mvhd");
    if (mvhd != null) length = _mp4Length(_read(raf, mvhd));
    VideoSize? size;
    for (final (name, trak) in _boxes(raf, moov)) {
      if (name != "trak") continue;
      final hdlr = _find(raf, trak, "mdia/hdlr");
      if (hdlr == null || !hasAscii(_read(raf, hdlr), 8, "vide")) continue;
      final tkhd = _find(raf, trak, "tkhd");
      if (tkhd == null) continue;
      size = _mp4Size(_read(raf, tkhd));
      if (size != null) break;
    }
    return (length: length, size: size);
  } on RangeError {
    return (length: null, size: null);
  } on FileSystemException {
    return (length: null, size: null);
  }
}

/// The length and picture size of the Matroska (or WebM) file in [raf]: its
/// `Info` element's `TimecodeScale` and `Duration`, and the first `Video`
/// element's `PixelWidth` and `PixelHeight`.
VideoProbe probeMkv(RandomAccessFile raf) {
  try {
    final segment = _elements(
      raf,
      0,
      raf.lengthSync(),
    ).where((element) => element.id == _segment).firstOrNull;
    if (segment == null) return (length: null, size: null);
    var scale = _defaultScale;
    double? units;
    VideoSize? size;
    for (final element in _elements(raf, segment.from, segment.to)) {
      // Info and Tracks sit in the segment's head, before the picture's
      // clusters.
      if (element.id == _cluster) break;
      if (element.id == _info) {
        for (final part in _elements(raf, element.from, element.to)) {
          if (part.id == _timecodeScale) scale = _number(raf, part);
          if (part.id == _duration) units = _durationUnits(raf, part);
        }
      }
      // A file's video track sits in its Tracks, in a TrackEntry.
      if (element.id == _tracks) {
        for (final track in _elements(raf, element.from, element.to)) {
          if (track.id != _trackEntry) continue;
          for (final part in _elements(raf, track.from, track.to)) {
            if (part.id == _video) size = _videoSize(raf, part) ?? size;
          }
        }
      }
    }
    return (length: _mkvLength(units, scale), size: size);
  } on RangeError {
    return (length: null, size: null);
  } on FileSystemException {
    return (length: null, size: null);
  }
}

const int _segment = 0x18538067;
const int _info = 0x1549a966;
const int _timecodeScale = 0x2ad7b1;
const int _duration = 0x4489;
const int _tracks = 0x1654ae6b;
const int _trackEntry = 0xae;
const int _video = 0xe0;
const int _pixelWidth = 0xb0;
const int _pixelHeight = 0xba;
const int _cluster = 0x1f43b675;

/// Nanoseconds per unit, the spec's default when a file has no
/// `TimecodeScale`.
const int _defaultScale = 1000000;

/// A picture wider or taller than this is damage.
const int _maxSide = 65535;

/// The most elements of one parent, and the largest value, read: more is
/// damage.
const int _maxElements = 10000;
const int _maxValue = 64 * 1024;

typedef _Element = ({int id, int from, int to});

/// The elements between [start] and [end], read as they are asked for.
Iterable<_Element> _elements(RandomAccessFile raf, int start, int end) sync* {
  var at = start;
  for (var i = 0; i < _maxElements && at < end; i++) {
    final head = readAt(raf, at, 12);
    final id = _variable(head, 0, keepMarker: true);
    if (id == null) return;
    final size = _variable(head, id.length, keepMarker: false);
    if (size == null) return;
    final from = at + id.length + size.length;
    // All ones is "unknown size": the element runs to the end of its parent.
    final unknown = size.value == (1 << (7 * size.length)) - 1;
    final to = unknown || size.value > end - from ? end : from + size.value;
    yield (id: id.value, from: from, to: to);
    at = to;
  }
}

/// The variable-length integer at [offset]: the leading zeros of its first
/// byte say how many bytes follow. IDs keep the marker bit, sizes drop it.
({int value, int length})? _variable(
  Uint8List bytes,
  int offset, {
  required bool keepMarker,
}) {
  if (offset >= bytes.length || bytes[offset] == 0) return null;
  var length = 1;
  while (bytes[offset] & (0x80 >> (length - 1)) == 0) {
    length++;
  }
  if (offset + length > bytes.length) return null;
  var value = keepMarker ? bytes[offset] : bytes[offset] & (0xff >> length);
  for (var i = 1; i < length; i++) {
    value = value << 8 | bytes[offset + i];
  }
  return (value: value, length: length);
}

Uint8List _bytes(RandomAccessFile raf, _Element element) {
  final length = element.to - element.from;
  return length > _maxValue ? Uint8List(0) : readAt(raf, element.from, length);
}

int _number(RandomAccessFile raf, _Element element) =>
    _bytes(raf, element).take(8).fold(0, (value, byte) => value << 8 | byte);

/// The `Duration` element's value: a float of 4 or 8 bytes, in units of the
/// `TimecodeScale`. Null when it is no float, or no time.
double? _durationUnits(RandomAccessFile raf, _Element element) {
  final bytes = _bytes(raf, element);
  if (bytes.length != 4 && bytes.length != 8) return null;
  final data = ByteData.sublistView(bytes);
  final value = bytes.length == 8 ? data.getFloat64(0) : data.getFloat32(0);
  return value.isFinite && value >= 0 ? value : null;
}

Duration? _mkvLength(double? units, int scale) {
  if (units == null || scale <= 0) return null;
  final nanoseconds = units * scale;
  // A length this large is damage.
  if (nanoseconds >= (1 << 62)) return null;
  return Duration(microseconds: nanoseconds ~/ 1000);
}

/// A `Video` element's picture size, from its `PixelWidth` and
/// `PixelHeight`. Null when either side is missing, or no picture.
VideoSize? _videoSize(RandomAccessFile raf, _Element element) {
  var width = 0;
  var height = 0;
  for (final part in _elements(raf, element.from, element.to)) {
    if (part.id == _pixelWidth) width = _number(raf, part);
    if (part.id == _pixelHeight) height = _number(raf, part);
  }
  if (width <= 0 || width > _maxSide || height <= 0 || height > _maxSide) {
    return null;
  }
  return (width: width, height: height);
}

/// The most boxes of one container, and the largest box, read: more is
/// damage.
const int _maxBoxes = 10000;
const int _maxBox = 16 * 1024 * 1024;

typedef _Span = ({int start, int end});

/// The boxes in [span], by name.
List<(String, _Span)> _boxes(RandomAccessFile raf, _Span span) {
  final boxes = <(String, _Span)>[];
  var at = span.start;
  while (at + 8 <= span.end && boxes.length < _maxBoxes) {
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
  return length > _maxBox ? Uint8List(0) : readAt(raf, span.start, length);
}

/// The `mvhd`'s length: the `duration` over the `timescale`, in
/// microseconds. Version 1 has wider times.
Duration? _mp4Length(Uint8List head) {
  final wide = head.isNotEmpty && head[0] == 1;
  final at = wide ? 20 : 12;
  if (head.length < (wide ? 32 : 20)) return null;
  final timescale = u32be(head, at);
  if (timescale == 0) return null;
  final duration = wide
      ? u32be(head, 24) * 0x100000000 + u32be(head, 28)
      : u32be(head, 16);
  // A duration this large is damage, and would overflow when scaled.
  if (duration >= (1 << 43)) return null;
  final microseconds = duration * 1000000 ~/ timescale;
  return microseconds <= 0 ? null : Duration(microseconds: microseconds);
}

/// The `tkhd`'s picture size: its width and height, 16.16 fixed point.
/// Version 1 has wider times before them.
VideoSize? _mp4Size(Uint8List head) {
  final at = head.isNotEmpty && head[0] == 1 ? 88 : 76;
  if (head.length < at + 8) return null;
  final width = u32be(head, at) >> 16;
  final height = u32be(head, at + 4) >> 16;
  // A zero side is damage.
  return width <= 0 || height <= 0 ? null : (width: width, height: height);
}

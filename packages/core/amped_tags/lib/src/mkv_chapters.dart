import "dart:convert";
import "dart:io";
import "dart:typed_data";

import "audiobook_info.dart";
import "tag_bytes.dart";

/// The chapters of the Matroska (or WebM) file in [raf]: those of its first
/// edition that are not hidden. A nameless one has an empty title. Empty when
/// it has none, or they are damaged.
List<Chapter> readMkvChapters(RandomAccessFile raf) {
  try {
    final length = raf.lengthSync();
    final segment = _elements(
      raf,
      0,
      length,
    ).where((element) => element.id == _segment).firstOrNull;
    if (segment == null) return const [];
    // Chapters written after the picture are pointed at by the seek head, so
    // the clusters between are never walked.
    int? sought;
    for (final element in _elements(raf, segment.from, segment.to)) {
      if (element.id == _chapters) return _read(raf, element);
      if (element.id == _seekHead) sought ??= _sought(raf, element);
      if (element.id == _cluster) break;
    }
    if (sought == null) return const [];
    final found = _elements(raf, segment.from + sought, segment.to).firstOrNull;
    return found?.id == _chapters ? _read(raf, found!) : const [];
  } on RangeError {
    return const [];
  } on FileSystemException {
    return const [];
  }
}

const int _segment = 0x18538067;
const int _seekHead = 0x114d9b74;
const int _seek = 0x4dbb;
const int _seekId = 0x53ab;
const int _seekPosition = 0x53ac;
const int _cluster = 0x1f43b675;
const int _chapters = 0x1043a770;
const int _edition = 0x45b9;
const int _atom = 0xb6;
const int _timeStart = 0x91;
const int _hidden = 0x98;
const int _display = 0x80;
const int _string = 0x85;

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

/// Where [seekHead] says the chapters are, from the segment's start.
int? _sought(RandomAccessFile raf, _Element seekHead) {
  for (final seek in _elements(raf, seekHead.from, seekHead.to)) {
    if (seek.id != _seek) continue;
    int? id;
    int? position;
    for (final element in _elements(raf, seek.from, seek.to)) {
      if (element.id == _seekId) id = _number(raf, element);
      if (element.id == _seekPosition) position = _number(raf, element);
    }
    if (id == _chapters) return position;
  }
  return null;
}

List<Chapter> _read(RandomAccessFile raf, _Element chapters) {
  final edition = _elements(
    raf,
    chapters.from,
    chapters.to,
  ).where((element) => element.id == _edition).firstOrNull;
  if (edition == null) return const [];
  final list = <Chapter>[];
  for (final atom in _elements(raf, edition.from, edition.to)) {
    if (atom.id != _atom) continue;
    var start = 0;
    var hidden = false;
    String? title;
    for (final element in _elements(raf, atom.from, atom.to)) {
      if (element.id == _timeStart) start = _number(raf, element);
      if (element.id == _hidden) hidden = _number(raf, element) == 1;
      if (element.id != _display) continue;
      for (final part in _elements(raf, element.from, element.to)) {
        if (part.id == _string) {
          title ??= utf8.decode(_bytes(raf, part), allowMalformed: true);
        }
      }
    }
    if (!hidden) {
      list.add(
        Chapter(
          start: Duration(microseconds: start ~/ 1000),
          title: title?.trim() ?? "",
        ),
      );
    }
  }
  return list;
}

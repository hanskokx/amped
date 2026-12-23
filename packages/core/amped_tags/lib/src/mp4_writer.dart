import "dart:convert";
import "dart:io";
import "dart:typed_data";

import "picture.dart";
import "tag_bytes.dart";
import "tag_failure.dart";
import "tag_model.dart";

/// Whether the file at [path] is an MP4 whose pictures can be written: an
/// audio file (M4A or M4B), not a video.
bool isMp4Audio(String path) {
  final lower = path.toLowerCase();
  return lower.endsWith(".m4a") || lower.endsWith(".m4b");
}

/// Replaces the cover art (`moov/udta/meta/ilst/covr`) of the MP4 [file] with
/// [pictures]; every other box is kept. MP4 does not say what a picture
/// shows, so the front cover goes first and file icons are left out.
///
/// The file is rebuilt in a copy that then takes its place. Anything that
/// could not be moved along safely, such as a damaged box or a fragmented
/// file, throws a [TagWriteException] and leaves the file as it was.
void writeMp4Pictures(File file, List<EmbeddedPicture> pictures) {
  final covers = [
    for (final picture in _frontFirst(pictures)) _data(picture),
  ];
  final FileEdit edit;
  final raf = file.openSync();
  try {
    final top = _topBoxes(raf);
    final moovs = top.where((box) => box.type == "moov").toList();
    if (moovs.length != 1 || top.any((box) => box.type == "moof")) _refuse();
    final moov = moovs.single;
    // The free space after `moov` is room to grow into.
    var end = moov.end;
    for (final box in top.skip(top.indexOf(moov) + 1)) {
      if (box.type != "free" && box.type != "skip") break;
      end = box.end;
    }
    if (moov.end - moov.start > _maxMoov) _refuse();
    final old = readAt(raf, moov.body, moov.end - moov.body);
    final payload = _withCovers(old, covers);
    if (payload == null) return;
    final built = _box("moov", payload);
    final room = end - moov.start - built.length;
    final Uint8List bytes;
    if (room == 0) {
      bytes = built;
    } else if (room >= 8) {
      bytes = _join([built, _box("free", Uint8List(room - 8))]);
    } else {
      // What follows moves, so the offsets that point at it move with it.
      _shiftOffsets(built, 8, built.length, from: end, by: -room);
      bytes = built;
    }
    edit = (start: moov.start, end: end, bytes: bytes);
  } finally {
    raf.closeSync();
  }
  editFile(file, [edit], inPlace: false);
}

/// The largest `moov` rewritten: a larger one is damage.
const int _maxMoov = 256 * 1024 * 1024;

Never _refuse() =>
    throw const TagWriteException.problem(TagProblem.unsafeMp4Layout);

Iterable<EmbeddedPicture> _frontFirst(List<EmbeddedPicture> pictures) {
  final shown = pictures.where(
    (picture) =>
        picture.type != ArtworkType.fileIcon &&
        picture.type != ArtworkType.otherFileIcon,
  );
  return [
    ...shown.where((picture) => picture.type == ArtworkType.frontCover),
    ...shown.where((picture) => picture.type != ArtworkType.frontCover),
  ];
}

/// The `data` box of one picture in `covr`.
Uint8List _data(EmbeddedPicture picture) {
  final kind = switch (sniffImageMime(picture.data)) {
    "image/gif" => 12,
    "image/jpeg" => 13,
    "image/png" => 14,
    "image/bmp" => 27,
    _ => throw const TagWriteException.problem(
      TagProblem.unsupportedPictureType,
    ),
  };
  return _box("data", _join([be32(kind), be32(0), picture.data]));
}

typedef _Box = ({String type, int start, int body, int end});

_Box? _header(List<int> head, int at, int end) {
  var size = u32be(head, 0);
  var headSize = 8;
  if (size == 1) {
    if (head.length < 16) return null;
    size = u32be(head, 8) * 0x100000000 + u32be(head, 12);
    headSize = 16;
  } else if (size == 0) {
    size = end - at;
  }
  if (size < headSize || size > end - at) return null;
  return (
    type: String.fromCharCodes(head, 4, 8),
    start: at,
    body: at + headSize,
    end: at + size,
  );
}

/// The boxes of the file, which have to cover all of it.
List<_Box> _topBoxes(RandomAccessFile raf) {
  final length = raf.lengthSync();
  final boxes = <_Box>[];
  var at = 0;
  while (at < length) {
    final head = readAt(raf, at, 16);
    final box = head.length < 8 ? null : _header(head, at, length);
    if (box == null) _refuse();
    boxes.add(box);
    at = box.end;
  }
  return boxes;
}

/// The boxes in [bytes] from [from] to [to]. Zeros too short to be a box
/// (QuickTime ends a list with four) are allowed at the end.
List<_Box> _boxesIn(Uint8List bytes, int from, int to) {
  final boxes = <_Box>[];
  var at = from;
  while (at < to) {
    if (to - at < 8) {
      if (bytes.sublist(at, to).any((byte) => byte != 0)) _refuse();
      break;
    }
    final head = Uint8List.sublistView(
      bytes,
      at,
      at + 16 > to ? to : at + 16,
    );
    final box = _header(head, at, to);
    if (box == null) _refuse();
    boxes.add(box);
    at = box.end;
  }
  return boxes;
}

Uint8List _join(List<List<int>> parts) {
  final builder = BytesBuilder(copy: false);
  for (final part in parts) {
    builder.add(part);
  }
  return builder.takeBytes();
}

Uint8List _box(String type, List<int> payload) =>
    _join([be32(8 + payload.length), latin1.encode(type), payload]);

/// [payload] with the box [type] replaced by what [change] makes of its
/// payload (of null when there is none, which adds it at the end). Null when
/// [change] has nothing to change.
Uint8List? _withChild(
  Uint8List payload,
  String type,
  Uint8List? Function(Uint8List? old) change, {
  bool Function(Uint8List child)? prefer,
}) {
  final boxes = _boxesIn(payload, 0, payload.length);
  final named = boxes.where((box) => box.type == type).toList();
  Uint8List body(_Box box) => Uint8List.sublistView(payload, box.body, box.end);
  final old =
      (prefer == null
          ? null
          : named.where((box) => prefer(body(box))).firstOrNull) ??
      named.firstOrNull;
  final made = change(old == null ? null : body(old));
  if (made == null) return null;
  final at = old?.start ?? (boxes.isEmpty ? 0 : boxes.last.end);
  return _join([
    Uint8List.sublistView(payload, 0, at),
    _box(type, made),
    Uint8List.sublistView(payload, old?.end ?? at),
  ]);
}

/// The `moov` [payload] with [covers] as its pictures, or null when there is
/// nothing to remove and nothing to add.
Uint8List? _withCovers(Uint8List payload, List<Uint8List> covers) => _withChild(
  payload,
  "udta",
  prefer: (udta) =>
      _boxesIn(udta, 0, udta.length).any((box) => box.type == "meta"),
  (udta) {
    if (udta == null && covers.isEmpty) return null;
    return _withChild(udta ?? Uint8List(0), "meta", (meta) {
      if (meta == null && covers.isEmpty) return null;
      // MP4 puts a version and flags before the child boxes; QuickTime does
      // not, and starts with its `hdlr` box.
      final lead = meta != null && hasAscii(meta, 4, "hdlr") ? 0 : 4;
      final children = meta == null
          ? _box("hdlr", _handler)
          : Uint8List.sublistView(meta, lead);
      final changed = _withChild(children, "ilst", (ilst) {
        final items = ilst ?? Uint8List(0);
        final boxes = _boxesIn(items, 0, items.length);
        if (covers.isEmpty && !boxes.any((box) => box.type == "covr")) {
          return null;
        }
        return _join([
          for (final box in boxes)
            if (box.type != "covr")
              Uint8List.sublistView(items, box.start, box.end),
          if (covers.isNotEmpty) _box("covr", _join(covers)),
        ]);
      });
      if (changed == null) return null;
      return _join([
        meta == null ? be32(0) : Uint8List.sublistView(meta, 0, lead),
        changed,
      ]);
    });
  },
);

/// The `hdlr` payload that says a `meta` box holds iTunes metadata.
final Uint8List _handler = _join([
  be32(0),
  be32(0),
  latin1.encode("mdirappl"),
  Uint8List(9),
]);

/// Adds [by] to every chunk offset in [moov] that is at or after [from].
void _shiftOffsets(
  Uint8List moov,
  int start,
  int end, {
  required int from,
  required int by,
}) {
  final data = ByteData.sublistView(moov);
  for (final box in _boxesIn(moov, start, end)) {
    switch (box.type) {
      case "trak" || "mdia" || "minf" || "stbl":
        _shiftOffsets(moov, box.body, box.end, from: from, by: by);
      // Offsets of a kind this writer does not move.
      case "saio":
        _refuse();
      case "stco" || "co64":
        final wide = box.type == "co64";
        final size = wide ? 8 : 4;
        if (box.end - box.body < 8) _refuse();
        final count = data.getUint32(box.body + 4);
        if (count > (box.end - box.body - 8) ~/ size) _refuse();
        for (var i = 0; i < count; i++) {
          final at = box.body + 8 + i * size;
          final offset = wide ? data.getUint64(at) : data.getUint32(at);
          if (offset < from) continue;
          final moved = offset + by;
          if (wide) {
            data.setUint64(at, moved);
          } else {
            if (moved > 0xffffffff) _refuse();
            data.setUint32(at, moved);
          }
        }
    }
  }
}

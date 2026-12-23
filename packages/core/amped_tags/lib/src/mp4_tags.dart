import "dart:io";
import "dart:typed_data";

import "picture.dart";
import "tag_bytes.dart";
import "tag_model.dart";

/// What an MP4 file (M4A, M4B, MP4, MOV) holds: its iTunes-style metadata
/// (`moov/udta/meta/ilst`) and the channels and sample rate of its sound.
/// Read only.
class Mp4Tags {
  final Map<TagField, String> fields = {};

  /// Every metadata item, in file order, by its atom name, or for a
  /// freeform (`----`) item by the name it gives itself.
  final List<TagEntry> entries = [];

  final List<EmbeddedPicture> pictures = [];

  /// Whether the file has a metadata list at all.
  bool hasTags = false;

  int? channels;
  int? sampleRate;

  /// The boxes that hold the ones read here.
  static const Set<String> _containers = {
    "moov",
    "udta",
    "trak",
    "mdia",
    "minf",
    "stbl",
  };

  /// The largest metadata value read: a larger one is damage.
  static const int _maxValue = 32 * 1024 * 1024;

  static const Map<String, TagField> _textItems = {
    "©nam": TagField.title,
    "©ART": TagField.artist,
    "aART": TagField.albumArtist,
    "©alb": TagField.album,
    "©day": TagField.year,
    "©gen": TagField.genre,
    "©cmt": TagField.comment,
    "©wrt": TagField.composer,
  };

  /// Reads the boxes of [raf]. A damaged or cut-off box ends the box it is
  /// in; what was read up to there is kept.
  static Mp4Tags read(RandomAccessFile raf) {
    final tags = Mp4Tags();
    tags._walk(raf, 0, raf.lengthSync());
    return tags;
  }

  /// Calls [visit] for each box between [start] and [end]: its name and
  /// where its payload starts and ends.
  static void _boxes(
    RandomAccessFile raf,
    int start,
    int end,
    void Function(String type, int from, int to) visit,
  ) {
    var at = start;
    while (at + 8 <= end) {
      final head = readAt(raf, at, 16);
      if (head.length < 8) return;
      var size = u32be(head, 0);
      var headSize = 8;
      if (size == 1) {
        if (head.length < 16) return;
        size = u32be(head, 8) * 0x100000000 + u32be(head, 12);
        headSize = 16;
      } else if (size == 0) {
        size = end - at;
      }
      if (size < headSize || size > end - at) return;
      visit(
        String.fromCharCodes(head, 4, 8),
        at + headSize,
        at + size,
      );
      at += size;
    }
  }

  void _walk(RandomAccessFile raf, int start, int end) {
    _boxes(raf, start, end, (type, from, to) {
      if (_containers.contains(type)) {
        _walk(raf, from, to);
      } else if (type == "meta") {
        // MP4 puts a version and flags before the child boxes; QuickTime
        // does not, and starts with its `hdlr` box.
        final head = readAt(raf, from, 8);
        final quickTime = hasAscii(head, 4, "hdlr");
        _walk(raf, quickTime ? from : from + 4, to);
      } else if (type == "stsd") {
        _readSampleEntries(raf, from + 8, to);
      } else if (type == "ilst") {
        hasTags = true;
        _boxes(raf, from, to, (name, from, to) => _item(raf, name, from, to));
      }
    });
  }

  /// The channel count and sample rate of an AAC or Apple Lossless track.
  void _readSampleEntries(RandomAccessFile raf, int start, int end) {
    _boxes(raf, start, end, (type, from, to) {
      if (type != "mp4a" && type != "alac") return;
      final entry = readAt(raf, from, 28);
      if (entry.length < 28) return;
      channels ??= u16be(entry, 16);
      // 16.16 fixed point.
      final rate = u16be(entry, 24);
      if (rate > 0) sampleRate ??= rate;
    });
  }

  void _item(RandomAccessFile raf, String item, int start, int end) {
    var name = item;
    final values = <(int, Uint8List)>[];
    _boxes(raf, start, end, (type, from, to) {
      final length = to - from;
      if (length > _maxValue) return;
      if (type == "name" && length > 4) {
        name = decodeText(readAt(raf, from + 4, length - 4));
      } else if (type == "data" && length >= 8) {
        final kind = u32be(readAt(raf, from, 4), 0);
        values.add((kind, readAt(raf, from + 8, length - 8)));
      }
    });
    for (final (kind, value) in values) {
      _value(name, kind, value);
    }
  }

  void _value(String name, int kind, Uint8List value) {
    if (name == "covr") {
      final mime = sniffImageMime(value);
      if (mime == null) return;
      pictures.add(
        EmbeddedPicture(
          type: ArtworkType.frontCover,
          mimeType: mime,
          data: value,
        ),
      );
      entries.add(TagEntry(name, "[picture]"));
      return;
    }
    TagField? field;
    String text;
    if ((name == "trkn" || name == "disk") && value.length >= 6) {
      final number = u16be(value, 2);
      final total = u16be(value, 4);
      field = name == "trkn" ? TagField.track : TagField.disc;
      text = number == 0 ? "" : (total == 0 ? "$number" : "$number/$total");
    } else if (name == "gnre" && value.length >= 2) {
      // The ID3v1 genre's number, plus one.
      final index = u16be(value, 0) - 1;
      field = TagField.genre;
      text = index >= 0 && index < id3Genres.length ? id3Genres[index] : "";
    } else if (name == "tmpo" || kind == 21) {
      var number = 0;
      for (final byte in value.take(8)) {
        number = number << 8 | byte;
      }
      field = name == "tmpo" ? TagField.bpm : null;
      text = "$number";
    } else if (kind == 1) {
      field = _textItems[name];
      text = trimNuls(decodeText(value));
    } else {
      text = "[${value.length} bytes]";
    }
    entries.add(TagEntry(name, text));
    if (field == TagField.year) {
      text = RegExp(r"^\d{4}").stringMatch(text) ?? text;
    }
    if (field != null && text.isNotEmpty) fields.putIfAbsent(field, () => text);
  }
}

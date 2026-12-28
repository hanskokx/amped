import "dart:convert";
import "dart:typed_data";

/// The groups the font list is shown in, in their order.
enum FontKind { monospaced, sansSerif, serif, script, decorative, other }

/// One family a font file holds.
typedef FontFace = ({String family, FontKind kind});

/// Reads [length] bytes of a font file from [offset].
typedef FontBytes = Uint8List Function(int offset, int length);

/// The faces of a `.ttf`, `.otf` or `.ttc` file; none for any other file or a
/// broken one.
List<FontFace> readFontFaces(FontBytes read) {
  try {
    final head = ByteData.sublistView(read(0, 12));
    final tag = head.getUint32(0);
    if (tag == 0x74746366) {
      // A collection: a font at each of the offsets listed.
      final count = head.getUint32(8);
      if (count > 512) return const [];
      final offsets = ByteData.sublistView(read(12, count * 4));
      return [
        for (var i = 0; i < count; i++) ?_face(read, offsets.getUint32(i * 4)),
      ];
    }
    if (tag != 0x00010000 && tag != 0x4F54544F && tag != 0x74727565) {
      return const [];
    }
    return [?_face(read, 0)];
  } on Object {
    // A file cut short or lying about its own offsets.
    return const [];
  }
}

FontFace? _face(FontBytes read, int start) {
  final count = ByteData.sublistView(read(start, 12)).getUint16(4);
  final records = ByteData.sublistView(read(start + 12, count * 16));
  ByteData? table(String tag, [int? atMost]) {
    final wanted = ByteData.sublistView(
      Uint8List.fromList(tag.codeUnits),
    ).getUint32(0);
    for (var i = 0; i < count; i++) {
      if (records.getUint32(i * 16) != wanted) continue;
      final length = records.getUint32(i * 16 + 12);
      return ByteData.sublistView(
        read(
          records.getUint32(i * 16 + 8),
          atMost != null && length > atMost ? atMost : length,
        ),
      );
    }
    return null;
  }

  final names = table("name");
  final family = names == null ? null : _family(names);
  // A name starting with a period is one of the system's own.
  if (family == null || family.startsWith(".")) return null;
  return (
    family: family,
    kind: _kind(family, table("post", 16), table("OS/2", 42)),
  );
}

// The family for typography (16) over the old, four-style one (1); of each,
// the English one of Windows over any other.
String? _family(ByteData names) {
  final strings = names.getUint16(4);
  String? best;
  var score = 0;
  for (var i = 0; i < names.getUint16(2); i++) {
    final at = 6 + i * 12;
    final platform = names.getUint16(at);
    final id = names.getUint16(at + 6);
    if (id != 1 && id != 16) continue;
    final english = platform == 3 && names.getUint16(at + 4) == 0x409;
    final rank = (id == 16 ? 4 : 0) + (english ? 2 : (platform == 3 ? 1 : 0));
    if (rank < score) continue;
    final bytes = Uint8List.sublistView(
      names,
      strings + names.getUint16(at + 10),
      strings + names.getUint16(at + 10) + names.getUint16(at + 8),
    );
    final text = platform == 1
        ? latin1.decode(bytes)
        : String.fromCharCodes([
            for (var j = 0; j + 1 < bytes.length; j += 2)
              bytes[j] << 8 | bytes[j + 1],
          ]);
    if (text.isEmpty) continue;
    best = text;
    score = rank;
  }
  return best;
}

FontKind _kind(String family, ByteData? post, ByteData? os2) {
  final fixed =
      post != null && post.lengthInBytes >= 16 && post.getUint32(12) != 0;
  if (os2 == null || os2.lengthInBytes < 42) {
    return fixed ? FontKind.monospaced : FontKind.other;
  }
  // PANOSE: what sort of face, its serifs and its proportion.
  final sort = os2.getUint8(32);
  final serifs = os2.getUint8(33);
  if (fixed || (sort == 2 && os2.getUint8(35) == 9)) return FontKind.monospaced;
  return switch (os2.getUint8(30)) {
    1 || 2 || 3 || 4 || 5 || 7 => FontKind.serif,
    8 => FontKind.sansSerif,
    9 => FontKind.decorative,
    10 => FontKind.script,
    _ => switch (sort) {
      2 when serifs >= 11 => FontKind.sansSerif,
      2 when serifs >= 2 => FontKind.serif,
      3 => FontKind.script,
      4 => FontKind.decorative,
      // Many say nothing of their serifs: the name does, or a text face
      // without them is taken to be sans serif.
      _ when family.toLowerCase().contains("sans") => FontKind.sansSerif,
      _ when family.toLowerCase().contains("serif") => FontKind.serif,
      2 => FontKind.sansSerif,
      _ => FontKind.other,
    },
  };
}

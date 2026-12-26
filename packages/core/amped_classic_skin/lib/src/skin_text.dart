import "dart:convert";

/// The text of a skin's [bytes], in the encodings Windows editors saved skin
/// files in: UTF-16 or UTF-8 by its byte order mark, then plain UTF-8, then
/// Latin-1, which reads any bytes.
String decodeSkinText(List<int> bytes) {
  if (bytes case [0xFF, 0xFE, ...]) return _utf16(bytes, bigEndian: false);
  if (bytes case [0xFE, 0xFF, ...]) return _utf16(bytes, bigEndian: true);
  try {
    // Drops a UTF-8 byte order mark.
    return utf8.decode(bytes);
  } on FormatException {
    return latin1.decode(bytes);
  }
}

String _utf16(List<int> bytes, {required bool bigEndian}) =>
    String.fromCharCodes([
      // From past the mark; an odd byte at the end is dropped.
      for (var i = 2; i + 1 < bytes.length; i += 2)
        bigEndian ? bytes[i] << 8 | bytes[i + 1] : bytes[i + 1] << 8 | bytes[i],
    ]);

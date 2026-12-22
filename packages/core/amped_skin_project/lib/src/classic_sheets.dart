/// The size of a classic bitmap: how big it usually is, and how much of it
/// the player reads.
class ClassicSheet {
  const ClassicSheet(
    this.name,
    this.width,
    this.height, {
    int? minWidth,
    int? minHeight,
  }) : minWidth = minWidth ?? width,
       minHeight = minHeight ?? height;

  /// The bitmap's name without the suffix.
  final String name;

  /// The full size.
  final int width;
  final int height;

  /// The smallest size that still holds every picture the player cannot do
  /// without. Between this and the full size only extras are missing (the
  /// volume slider's thumb, say).
  final int minWidth;
  final int minHeight;

  /// The full size as `275x116`.
  String get size => "${width}x$height";
}

/// The bitmaps the classic loader reads, in the sizes `amped_classic_skin`
/// cuts them by.
const List<ClassicSheet> classicSheets = [
  ClassicSheet("main", 275, 116),
  ClassicSheet("titlebar", 344, 87, minWidth: 302, minHeight: 56),
  ClassicSheet("cbuttons", 136, 36),
  ClassicSheet("shufrep", 92, 85),
  ClassicSheet("volume", 68, 433, minHeight: 418),
  ClassicSheet("balance", 68, 433, minWidth: 47, minHeight: 418),
  ClassicSheet("posbar", 307, 10, minWidth: 248),
  ClassicSheet("monoster", 58, 24, minWidth: 56),
  ClassicSheet("playpaus", 42, 9, minWidth: 39),
  ClassicSheet("numbers", 99, 13, minWidth: 90),
  ClassicSheet("nums_ex", 108, 13),
  ClassicSheet("text", 155, 74, minHeight: 18),
  ClassicSheet("eqmain", 275, 315, minHeight: 292),
  ClassicSheet("eq_ex", 275, 82, minHeight: 56),
  ClassicSheet("pledit", 280, 186, minWidth: 276, minHeight: 110),
  ClassicSheet("gen", 194, 109, minWidth: 178, minHeight: 103),
  ClassicSheet("video", 234, 119, minWidth: 233),
];

/// The sheet named [name], or null when the loader reads no bitmap of that
/// name.
ClassicSheet? classicSheet(String name) {
  for (final sheet in classicSheets) {
    if (sheet.name == name) return sheet;
  }
  return null;
}

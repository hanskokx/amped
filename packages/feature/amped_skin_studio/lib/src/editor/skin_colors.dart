/// The colors written in a classic skin's `pledit.txt` and `viscolor.txt`,
/// found by the rules the player reads them by.
library;

/// A color a line of a skin's text file sets.
class SkinColor {
  const SkinColor(this.line, this.color);

  /// The line, from 1.
  final int line;

  /// `0xFFRRGGBB`.
  final int color;
}

/// What a part of a skin's text file is for.
enum SkinSection {
  text,
  misc,
  visBackground,
  visDots,
  visSpectrum,
  visScope,
  visPeaks,
}

/// The section of the file at [path] to explain at [offset] of [text]: a
/// header of `pledit.txt`, or a color line of `viscolor.txt`, which has no
/// headers and is read by the number of its colors. That number, from 1, is
/// given with it, and is 0 for a header.
({SkinSection section, int number})? skinSectionAt(
  String path,
  String text,
  int offset,
) {
  for (final (number, at, line) in _lines(text)) {
    if (offset < at || offset > at + line.length) continue;
    switch (path.split("/").last.toLowerCase()) {
      case "pledit.txt":
        final header = RegExp(r"^\s*\[([^\]]+)\]").firstMatch(line);
        return switch (header?[1]?.trim().toLowerCase()) {
          "text" => (section: SkinSection.text, number: 0),
          "misc" => (section: SkinSection.misc, number: 0),
          _ => null,
        };
      case "viscolor.txt":
        final colored = _visualization(text)
            .indexWhere((c) => c.line == number);
        if (colored < 0) return null;
        final section = switch (colored) {
          0 => SkinSection.visBackground,
          1 => SkinSection.visDots,
          < 18 => SkinSection.visSpectrum,
          < 23 => SkinSection.visScope,
          _ => SkinSection.visPeaks,
        };
        return (section: section, number: colored + 1);
    }
    return null;
  }
  return null;
}

// A color with the stretches of the text that spell it: one of hex digits, or
// one for each of red, green and blue.
typedef _Written = ({int line, int color, List<(int, int)> parts});

const Set<String> _playlistKeys = {
  "normal",
  "current",
  "normalbg",
  "selectedbg",
  "mbfg",
  "mbbg",
};

/// How many lines of `viscolor.txt` the player takes a color from.
const int _visColorCount = 24;

/// The colors [text] of the file at [path] sets; none for any other file.
List<SkinColor> skinColorsIn(String path, String text) => [
  for (final c in _read(path, text)) SkinColor(c.line, c.color),
];

/// [text] with [color] written on [line], spelled as the color there was; the
/// text as it is when that line sets none.
String withSkinColor(String path, String text, int line, int color) {
  final written = _read(path, text).where((c) => c.line == line).firstOrNull;
  if (written == null) return text;
  final rgb = color & 0xFFFFFF;
  final values = written.parts.length == 1
      ? [rgb.toRadixString(16).padLeft(6, "0").toUpperCase()]
      : ["${rgb >> 16}", "${(rgb >> 8) & 255}", "${rgb & 255}"];
  var result = text;
  // From the end, so that the offsets before stay right.
  for (var i = written.parts.length - 1; i >= 0; i--) {
    final (start, end) = written.parts[i];
    result = result.replaceRange(start, end, values[i]);
  }
  return result;
}

/// [text] of the file at [path] with a carriage return that stands alone, as
/// old computers ended a line, made the `\r\n` of a skin's text files; other
/// files as they are.
String withSkinLineEnds(String path, String text) =>
    switch (path.split("/").last.toLowerCase()) {
      "pledit.txt" || "viscolor.txt" => text.replaceAll(_loneReturn, "\r\n"),
      _ => text,
    };

final RegExp _loneReturn = RegExp(r"\r(?!\n)");

List<_Written> _read(String path, String text) =>
    switch (path.split("/").last.toLowerCase()) {
      "pledit.txt" => _playlist(text),
      "viscolor.txt" => _visualization(text),
      _ => const [],
    };

// The lines of a text with their number and the offset each starts at.
Iterable<(int, int, String)> _lines(String text) sync* {
  var number = 1;
  var at = 0;
  for (final line in text.split("\n")) {
    yield (number++, at, line);
    at += line.length + 1;
  }
}

List<_Written> _playlist(String text) {
  final colors = <_Written>[];
  String? section;
  for (final (number, at, line) in _lines(text)) {
    final trimmed = line.trim();
    if (trimmed.startsWith(";") || trimmed.startsWith("#")) continue;
    if (trimmed.startsWith("[")) {
      section = RegExp(
        r"\[([^\]]+)\]",
      ).firstMatch(trimmed)?.group(1)?.trim().toLowerCase();
      continue;
    }
    final equals = line.indexOf("=");
    if (section != "text" || equals < 0) continue;
    final key = line.substring(0, equals).trim().toLowerCase();
    if (!_playlistKeys.contains(key)) continue;
    final after = line.substring(equals + 1);
    final value = after.trim();
    final digits = value.startsWith("#") ? value.substring(1) : value;
    final parsed = int.tryParse(digits, radix: 16);
    if (parsed == null) continue;
    final end =
        at + equals + 1 + after.length - after.trimLeft().length + value.length;
    colors.add((
      line: number,
      color: 0xFF000000 | (parsed & 0xFFFFFF),
      parts: [(end - digits.length, end)],
    ));
  }
  return colors;
}

List<_Written> _visualization(String text) {
  final colors = <_Written>[];
  for (final (number, at, line) in _lines(text)) {
    final numbers = RegExp(r"\d+").allMatches(line).take(3).toList();
    if (numbers.length < 3) continue;
    final [r, g, b] = [
      // One too long to be read is as full as any over 255.
      for (final n in numbers) (int.tryParse(n[0]!) ?? 255).clamp(0, 255),
    ];
    colors.add((
      line: number,
      color: 0xFF000000 | (r << 16) | (g << 8) | b,
      parts: [for (final n in numbers) (at + n.start, at + n.end)],
    ));
    if (colors.length == _visColorCount) break;
  }
  return colors;
}

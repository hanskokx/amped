/// The extended glyph set: what a skin's `text.bmp` has no cell for.
///
/// `text.bmp` only covers A–Z, digits and a little punctuation, so a title in
/// Spanish, Greek or Russian came out with blanks where its letters should
/// be. This is a built-in, skin-independent sheet of 5×6 glyphs in the same
/// grid, drawn as pixel rows here and in each skin's own text colors by the
/// skin that needs it (a classic skin's `TextFont`, a modern skin's bitmap
/// fonts).
///
/// Like `text.bmp`, it has capitals only: a lowercase letter is drawn as its
/// capital. A capital with a mark on it is five rows of letter under a row of
/// mark, which is all the 6 pixels of height leave, so marks that sit alike
/// in one row (a dot above and an acute, a caron and a breve) look alike.
///
/// Covered: Latin-1, Latin Extended-A, Greek, Cyrillic, and the common
/// punctuation and symbols. Scripts that need more pixels than this (CJK,
/// Arabic, Hebrew, Thai, Indic) are not.
library;

import "dart:ui" as ui;

import "skin_sprite.dart";

/// The glyph cell, as a classic skin's `text.bmp` has.
const int extendedGlyphWidth = 5;
const int extendedGlyphHeight = 6;

/// One row of a glyph: `#` is ink, anything else is paper.
typedef _Rows = List<String>;

/// The marks over a capital, as the one row they get.
const Map<String, String> _marks = {
  "acute": "..#.",
  "grave": ".#..",
  "circumflex": ".##.",
  "tilde": "##.#",
  "diaeresis": "#..#",
  "ring": "##..",
  "caron": "#.#.",
  "breve": "#.#.",
  "macron": "####",
  "dot": "..#.",
  "doubleAcute": "..##",
};

/// The combining marks that put a mark of [_marks] on the letter before them,
/// for text that spells `ñ` as `n` and a separate tilde.
const Map<int, String> _combining = {
  0x0300: "grave",
  0x0301: "acute",
  0x0302: "circumflex",
  0x0303: "tilde",
  0x0304: "macron",
  0x0306: "breve",
  0x0307: "dot",
  0x0308: "diaeresis",
  0x030A: "ring",
  0x030B: "doubleAcute",
  0x030C: "caron",
};

/// Capitals that are a mark on a letter: the mark, the letters it is on and
/// the capitals under them, in the same order.
const List<(String, String, String)> _marked = [
  ("acute", "ÁÉÍÓÚÝĆĹŃŔŚŹ", "AEIOUYCLNRSZ"),
  ("acute", "ΆΈΉΊΌΎΏЃЌ", "ΑΕΗΙΟΥΩГК"),
  ("grave", "ÀÈÌÒÙ", "AEIOU"),
  ("circumflex", "ÂÊÎÔÛĈĜĤĴŜŴŶ", "AEIOUCGHJSWY"),
  ("tilde", "ÃÑÕĨŨ", "ANOIU"),
  ("diaeresis", "ÄËÏÖÜŸΪΫЁЇ", "AEIOUYΙΥЕІ"),
  ("ring", "ÅŮ", "AU"),
  ("caron", "ČĎĚŇŘŠŤŽǍǏǑǓ", "CDENRSTZAIOU"),
  ("breve", "ĂĔĞĬŎŬЙЎ", "AEGIOUИУ"),
  ("macron", "ĀĒĪŌŪ", "AEIOU"),
  ("dot", "ĊĖĠİŻ", "CEGIZ"),
  ("doubleAcute", "ŐŰ", "OU"),
];

/// Capitals drawn as the letter they are a variant of: a cedilla or an
/// ogonek goes under the letter, where there is no row left for it.
const Map<String, String> _alias = {
  // Latin
  "Ç": "C", "Ş": "S", "Ţ": "T", "Ģ": "G", "Ķ": "K", "Ļ": "L", "Ņ": "N",
  "Ŗ": "R", "Ą": "A", "Ę": "E", "Į": "I", "Ų": "U", "Ł": "L", "Đ": "D",
  "Ð": "D", "Ħ": "H", "Ŧ": "T", "Ŀ": "L", "Ŋ": "N", "Ș": "S", "Ț": "T",
  "Ĳ": "I", "Ǧ": "G",
  // Greek letters that are Latin ones
  "Α": "A", "Β": "B", "Ε": "E", "Ζ": "Z", "Η": "H", "Ι": "I", "Κ": "K",
  "Μ": "M", "Ν": "N", "Ο": "O", "Ρ": "P", "Τ": "T", "Υ": "Y", "Χ": "X",
  // Cyrillic letters that are Latin ones
  "А": "A", "В": "B", "Е": "E", "К": "K", "М": "M", "Н": "H", "О": "O",
  "Р": "P", "С": "C", "Т": "T", "Х": "X", "У": "Y", "І": "I", "Ј": "J",
  "Ѕ": "S",
  // Cyrillic letters that are Greek ones, or near
  "П": "Π", "Ф": "Φ", "Г": "Γ", "Ґ": "Γ", "Ѓ": "Γ",
};

/// Punctuation `text.bmp` already has, in its typographic forms.
const Map<String, String> _plain = {
  "–": "-",
  "—": "-",
  "−": "-",
  "‐": "-",
  "‑": "-",
  "‘": "'",
  "’": "'",
  "′": "'",
  "´": "'",
  "“": '"',
  "”": '"',
  "„": '"',
  "″": '"',
  "‚": ",",
  "‹": "<",
  "›": ">",
  "¦": "|",
  "∕": "/",
};

/// The five rows of a capital, letter or not. They go under a mark's row.
const Map<String, _Rows> _bodies = {
  "A": [".##.", "#..#", "####", "#..#", "#..#"],
  "B": ["###.", "#..#", "###.", "#..#", "###."],
  "C": [".###", "#...", "#...", "#...", ".###"],
  "D": ["###.", "#..#", "#..#", "#..#", "###."],
  "E": ["####", "#...", "###.", "#...", "####"],
  "F": ["####", "#...", "###.", "#...", "#..."],
  "G": [".###", "#...", "#.##", "#..#", ".###"],
  "H": ["#..#", "#..#", "####", "#..#", "#..#"],
  "I": ["###.", ".#..", ".#..", ".#..", "###."],
  "J": ["..##", "...#", "...#", "#..#", ".##."],
  "K": ["#..#", "#.#.", "##..", "#.#.", "#..#"],
  "L": ["#...", "#...", "#...", "#...", "####"],
  "M": ["#..#", "####", "####", "#..#", "#..#"],
  "N": ["#..#", "##.#", "#.##", "#..#", "#..#"],
  "O": [".##.", "#..#", "#..#", "#..#", ".##."],
  "P": ["###.", "#..#", "###.", "#...", "#..."],
  "Q": [".##.", "#..#", "#..#", "#.##", ".###"],
  "R": ["###.", "#..#", "###.", "#.#.", "#..#"],
  "S": [".###", "#...", ".##.", "...#", "###."],
  "T": ["###.", ".#..", ".#..", ".#..", ".#.."],
  "U": ["#..#", "#..#", "#..#", "#..#", ".##."],
  "V": ["#..#", "#..#", "#..#", ".##.", ".##."],
  "W": ["#..#", "#..#", "####", "####", "#..#"],
  "X": ["#..#", "#..#", ".##.", "#..#", "#..#"],
  "Y": ["#..#", "#..#", ".##.", ".#..", ".#.."],
  "Z": ["####", "...#", ".##.", "#...", "####"],
  // Latin letters of their own
  "Æ": [".####", "#.#..", "####.", "#.#..", "#.###"],
  "Œ": [".####", "#.#..", "#.###", "#.#..", ".####"],
  "Ø": [".###", "#.##", "#.#.", "##.#", "###."],
  "Þ": ["#...", "###.", "#..#", "###.", "#..."],
  "ß": [".##.", "#.#.", "#.#.", "#..#", "#.#."],
  // Greek
  "Γ": ["####", "#...", "#...", "#...", "#..."],
  "Δ": [".##.", ".##.", "#..#", "#..#", "####"],
  "Θ": [".##.", "#..#", "####", "#..#", ".##."],
  "Λ": [".##.", ".##.", "#..#", "#..#", "#..#"],
  "Ξ": ["####", "....", ".##.", "....", "####"],
  "Π": ["####", "#..#", "#..#", "#..#", "#..#"],
  "Σ": ["####", "#...", ".#..", "#...", "####"],
  "Φ": [".##.", "####", "#..#", "####", ".##."],
  "Ψ": ["#..#", "#..#", "####", ".##.", ".##."],
  "Ω": [".##.", "#..#", "#..#", ".##.", "####"],
  // Cyrillic
  "Б": ["####", "#...", "###.", "#..#", "###."],
  "Д": [".###", ".#.#", ".#.#", "####", "#..#"],
  "Ж": ["#.#.#", ".###.", "..#..", ".###.", "#.#.#"],
  "З": ["###.", "...#", ".##.", "...#", "###."],
  "И": ["#..#", "#.##", "##.#", "#..#", "#..#"],
  "Л": ["..##", ".#.#", "#..#", "#..#", "#..#"],
  "Ц": ["#..#", "#..#", "#..#", "####", "...#"],
  "Ч": ["#..#", "#..#", ".###", "...#", "...#"],
  "Ш": ["#.#.#", "#.#.#", "#.#.#", "#.#.#", "#####"],
  "Щ": ["#.#.#", "#.#.#", "#.#.#", "#####", "....#"],
  "Ъ": ["##..", ".#..", ".##.", ".#.#", ".##."],
  "Ы": ["#...#", "#...#", "###.#", "#.#.#", "###.#"],
  "Ь": ["#...", "#...", "###.", "#..#", "###."],
  "Э": ["###.", "...#", ".###", "...#", "###."],
  "Ю": ["#.##.", "#.#.#", "###.#", "#.#.#", "#.##."],
  "Я": [".###", "#..#", ".###", ".#.#", "#..#"],
  "Є": [".###", "#...", "###.", "#...", ".###"],
};

/// The capitals in four rows, for under a mark.
const Map<String, _Rows> _small = {
  "A": [".##.", "#..#", "####", "#..#"],
  "B": ["###.", "#.#.", "#..#", "###."],
  "C": [".###", "#...", "#...", ".###"],
  "D": ["###.", "#..#", "#..#", "###."],
  "E": ["####", "###.", "#...", "####"],
  "F": ["####", "###.", "#...", "#..."],
  "G": [".###", "#...", "#.##", ".###"],
  "H": ["#..#", "####", "#..#", "#..#"],
  "I": ["###.", ".#..", ".#..", "###."],
  "J": ["..##", "...#", "#..#", ".##."],
  "K": ["#..#", "##..", "#.#.", "#..#"],
  "L": ["#...", "#...", "#...", "####"],
  "M": ["####", "####", "#..#", "#..#"],
  "N": ["##.#", "#.##", "#..#", "#..#"],
  "O": [".##.", "#..#", "#..#", ".##."],
  "P": ["###.", "#..#", "###.", "#..."],
  "Q": [".##.", "#..#", "#.##", ".###"],
  "R": ["###.", "#..#", "###.", "#..#"],
  "S": [".###", "##..", "..##", "###."],
  "T": ["###.", ".#..", ".#..", ".#.."],
  "U": ["#..#", "#..#", "#..#", ".##."],
  "V": ["#..#", "#..#", ".##.", ".##."],
  "W": ["#..#", "####", "####", "#..#"],
  "X": ["#..#", ".##.", ".##.", "#..#"],
  "Y": ["#..#", ".##.", ".#..", ".#.."],
  "Z": ["####", "..#.", ".#..", "####"],
  "Г": ["####", "#...", "#...", "#..."],
  "И": ["#..#", "#.##", "##.#", "#..#"],
  "Ω": [".##.", "#..#", ".##.", "####"],
};

/// Whole glyphs of six rows, for what stands on or under the baseline.
const Map<String, _Rows> _full = {
  "¿": ["..#.", "....", "..#.", ".#..", "#..#", ".##."],
  "¡": ["..#.", "....", "..#.", "..#.", "..#.", "..#."],
  "«": ["....", "..#.", ".#..", "#...", ".#..", "..#."],
  "»": ["....", "#...", ".#..", "..#.", ".#..", "#..."],
  "€": ["....", ".###", "#...", "###.", "#...", ".###"],
  "£": ["....", "..##", ".#..", "###.", ".#..", "####"],
  "¥": ["....", "#..#", ".##.", "####", ".##.", ".##."],
  "°": [".##.", "#..#", ".##.", "....", "....", "...."],
  "×": ["....", "....", "#..#", ".##.", "#..#", "...."],
  "÷": ["....", "..#.", "####", "..#.", "....", "...."],
  "±": ["....", ".#..", "###.", ".#..", "....", "###."],
  "•": ["....", "....", ".##.", ".##.", "....", "...."],
  "·": ["....", "....", ".##.", ".##.", "....", "...."],
  "…": [".....", ".....", ".....", ".....", ".....", "#.#.#"],
  ";": ["....", "....", ".#..", "....", ".#..", "#..."],
  "|": [".#..", ".#..", ".#..", ".#..", ".#..", ".#.."],
};

/// Every glyph of the sheet, by the rows it is drawn from, in a fixed order.
final List<_Rows> _cells = [];
final Map<String, int> _cellOfRows = {};

int _cellFor(_Rows rows) {
  final padded = [
    for (final row in rows)
      row.padRight(extendedGlyphWidth, ".").substring(0, extendedGlyphWidth),
  ];
  final key = padded.join("/");
  return _cellOfRows.putIfAbsent(key, () {
    _cells.add(padded);
    return _cells.length - 1;
  });
}

/// [letter] under [mark]. A mark touching the top of a letter reads as part
/// of it (an `Ñ` came out as an `N` with a heavy top), so the letter is its
/// four-row form under a blank row; one with no such form goes right under
/// the mark.
_Rows _under(String mark, String letter) {
  final key = _alias[letter] ?? letter;
  final small = _small[key];
  if (small != null) return [_marks[mark]!, "....", ...small];
  return [_marks[mark]!, ..._bodies[key]!];
}

_Rows get _noMark => const ["...."];

/// The cell of every character the sheet draws, built once.
final Map<String, int> _cellOfChar = _build();

Map<String, int> _build() {
  final map = <String, int>{};
  for (final MapEntry(:key, :value) in _full.entries) {
    map[key] = _cellFor(value);
  }
  for (final MapEntry(:key, :value) in _bodies.entries) {
    map[key] = _cellFor([..._noMark, ...value]);
  }
  for (final MapEntry(:key, :value) in _alias.entries) {
    final body = _bodies[value];
    if (body != null) map[key] = _cellFor([..._noMark, ...body]);
  }
  for (final (mark, chars, bases) in _marked) {
    final on = chars.runes.map(String.fromCharCode).toList();
    final under = bases.runes.map(String.fromCharCode).toList();
    assert(on.length == under.length, "$mark: ${on.length} vs ${under.length}");
    for (var i = 0; i < on.length; i++) {
      map[on[i]] = _cellFor(_under(mark, under[i]));
    }
  }
  // Any of the letters with any mark, for a mark written on its own.
  for (final letter in _bodies.keys) {
    for (final mark in _combining.values) {
      _cellFor(_under(mark, letter));
    }
  }
  return map;
}

/// The five rows of the capital [letter], or null if there are none.
_Rows? _bodyOf(String letter) {
  return _bodies[_alias[letter] ?? letter];
}

/// The sheet's glyphs, each as [glyphHeight] rows of [extendedGlyphWidth] characters.
List<List<String>> get extendedGlyphCells {
  final built = _cellOfChar;
  assert(built.isNotEmpty);
  return _cells;
}

/// The cell of [cluster], one character as the user sees it, or null if the
/// sheet has no glyph for it.
///
/// A lowercase letter has its capital's. A letter with a combining mark after
/// it (`n` and U+0303) has the glyph of the letter with the mark.
int? extendedGlyphCell(String cluster) {
  final cells = _cellOfChar;
  final runes = cluster.runes.toList();
  if (runes.isEmpty) return null;
  if (runes.length == 1) {
    final char = String.fromCharCode(runes.single);
    final plain = _plain[char];
    if (plain != null) return null;
    final direct = cells[char];
    if (direct != null) return direct;
    final upper = char.toUpperCase();
    if (upper.runes.length != 1) return null;
    return cells[upper];
  }
  final mark = _combining[runes[1]];
  if (mark == null || runes.length > 2) return null;
  final letter = String.fromCharCode(runes.first).toUpperCase();
  if (_bodyOf(letter) == null) return null;
  return _cellFor(_under(mark, letter));
}

/// The rows of the glyph [extendedGlyphCell] gives for [cluster], or null.
List<String>? extendedGlyphRows(String cluster) {
  final cell = extendedGlyphCell(cluster);
  return cell == null ? null : extendedGlyphCells[cell];
}

/// What [char] is in the ASCII set `text.bmp` has, for typographic
/// punctuation, or null when it isn't any.
String? plainEquivalent(String char) => _plain[char];

/// Paints [rows] (a glyph of the sheet) into [cell], a skin's own character
/// cell of any size, in the color of one pixel of the skin's own font.
///
/// The glyph's pixels are scaled up by whole numbers as far as the cell
/// allows and the glyph is centered in it. Where that is more than one, each
/// pixel is a dot a pixel smaller than its place, which is how the dotted
/// fonts of modern skins look; the pixels of the skin's [ink] bitmap crop
/// [inkPixel] stand for the dot's color, so a color theme that changed the
/// bitmap changed these too. A glyph wider than the cell is cut off at its
/// right. [baseline] is where the font's own capitals end, in pixels from the
/// top of the cell (exclusive): the glyph's capital stands on it, and its
/// mark is above the font's capitals.
void paintExtendedGlyph(
  ui.Canvas canvas,
  List<String> rows,
  ui.Rect cell, {
  required ui.Image ink,
  required ui.Offset inkPixel,
  required ui.Paint paint,
  int? baseline,
}) {
  // One glyph pixel is a step of the cell's width over the glyph's, at least
  // one.
  final step = (cell.width ~/ extendedGlyphWidth).clamp(1, 1 << 16);
  final dot = step > 1 ? step - 1 : 1;
  final lines = rows.length;
  final left =
      cell.left +
      ((cell.width - extendedGlyphWidth * step) / 2).floor().clamp(0, 1 << 16);
  // The glyph's last row on the font's own baseline when it has one, else in
  // the middle of the cell.
  final top = baseline != null
      ? cell.top + baseline - dot - (lines - 1) * step
      : cell.top + ((cell.height - lines * step) / 2).floor();
  final source = ui.Rect.fromLTWH(inkPixel.dx, inkPixel.dy, 1, 1);
  for (var line = 0; line < lines; line++) {
    final row = rows[line];
    for (var x = 0; x < extendedGlyphWidth; x++) {
      if (row[x] != "#") continue;
      final to = ui.Rect.fromLTWH(
        left + x * step,
        top + line * step,
        dot.toDouble(),
        dot.toDouble(),
      ).intersect(cell);
      if (to.width <= 0 || to.height <= 0) continue;
      drawSkinSprite(canvas, ink, source, to, paint);
    }
  }
}

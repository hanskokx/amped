import "dart:typed_data";
import "dart:ui" as ui;

import "package:amped_fallback_fonts/amped_fallback_fonts.dart";
import "package:amped_skin/amped_skin.dart";
import "package:flutter/widgets.dart";

/// The colors a skin's `text.bmp` is drawn in, a pair for each of the glyph's
/// six rows: skins often shade their text from top to bottom.
class TextPalette {
  const TextPalette({required this.ink, required this.paper});

  /// The classic green on black, for a skin that has no text bitmap.
  static const TextPalette classic = TextPalette(
    ink: [ui.Color(0xFF00E200)],
    paper: [ui.Color(0xFF000000)],
  );

  /// Reads the colors off a decoded `text.bmp`: the paper is the blank cell's
  /// (at x = 150), and the ink, row by row, is the letters' pixel farthest
  /// from it.
  factory TextPalette.fromBitmap(Uint8List rgba, int width, int height) {
    if (width < 155 || height < TextFont.charHeight) return classic;
    int at(int x, int y) {
      final i = (y * width + x) * 4;
      return 0xFF000000 | (rgba[i] << 16) | (rgba[i + 1] << 8) | rgba[i + 2];
    }

    int distance(int a, int b) {
      final dr = ((a >> 16) & 0xFF) - ((b >> 16) & 0xFF);
      final dg = ((a >> 8) & 0xFF) - ((b >> 8) & 0xFF);
      final db = (a & 0xFF) - (b & 0xFF);
      return dr * dr + dg * dg + db * db;
    }

    final ink = <ui.Color>[];
    final paper = <ui.Color>[];
    for (var y = 0; y < TextFont.charHeight; y++) {
      final background = at(150, y);
      var best = background;
      var far = 0;
      // The letters of the first row and the digits of the second.
      for (final row in const [0, 6]) {
        for (var x = 0; x < 150; x++) {
          final color = at(x, row + y);
          final d = distance(color, background);
          if (d > far) {
            far = d;
            best = color;
          }
        }
      }
      paper.add(ui.Color(background));
      ink.add(ui.Color(best));
    }
    // A row whose glyphs have no ink at all takes the ink of one that has.
    final inked = [
      for (var y = 0; y < ink.length; y++)
        if (ink[y] != paper[y]) ink[y],
    ];
    if (inked.isNotEmpty) {
      for (var y = 0; y < ink.length; y++) {
        if (ink[y] == paper[y]) ink[y] = inked.first;
      }
    }
    return TextPalette(ink: ink, paper: paper);
  }

  /// The ink of each row, top first; fewer than six repeat the last.
  final List<ui.Color> ink;

  /// The paper of each row, top first; fewer than six repeat the last.
  final List<ui.Color> paper;

  ui.Color inkAt(int row) => ink[row.clamp(0, ink.length - 1)];
  ui.Color paperAt(int row) => paper[row.clamp(0, paper.length - 1)];
}

/// Glyph mapping for the skin's small text font (text.bmp, 5×6 per character).
///
/// Mirrors `getXYfromChar` in the original draw.cpp: A–Z and a–z live in row 0
/// at `c * 5`, digits 0–9 and punctuation in row 1 (y = 6), the extended
/// characters `?`/`*` in row 2 (y = 12), and `"`/`@` at x = 26/27 in row 0.
/// Unknown characters and a space use the blank 5×6 glyph at (30, 0).
///
/// What `text.bmp` has no cell for (accented letters, Greek, Cyrillic, more
/// punctuation) comes from the built-in extended sheet, drawn in the skin's
/// own text colors; see `extended_glyphs.dart`.
class TextFont {
  TextFont(this.image, {this.palette = TextPalette.classic});

  static const double charWidth = 5;
  static const double charHeight = 6;

  final ui.Image image;

  /// The colors the extended glyphs are drawn in.
  final TextPalette palette;
  final Map<String, Rect> _glyphCache = {};
  ui.Image? _extended;

  /// The extended sheet in this skin's colors, drawn on first use.
  ui.Image get extendedSheet => _extended ??= _paintExtendedSheet(palette);

  /// Draws [char] (one character as the user sees it) into [dst]: from the
  /// skin's `text.bmp` when it has it, else from the extended sheet, else
  /// blank.
  void paintGlyph(Canvas canvas, String char, Rect dst, Paint paint) {
    if (usesSystemFont(char)) {
      _paintSystem(canvas, char, dst, paint);
      return;
    }
    final cell = _needsExtended(char) ? extendedGlyphCell(char) : null;
    if (cell != null) {
      drawSkinSprite(
        canvas,
        extendedSheet,
        _cellRect(cell),
        dst,
        paint,
      );
      return;
    }
    drawSkinSprite(canvas, image, glyphRect(char), dst, paint);
  }

  /// Whether [char] is drawn in the system's font: it has no cell in
  /// `text.bmp` or the built-in sheet (runes, CJK, Arabic, Hebrew, Thai,
  /// Indic...) and shows something.
  static bool usesSystemFont(String char) {
    if (char.isEmpty) return false;
    final first = char.runes.first;
    if (first < 0x80 || plainEquivalent(char) != null) return false;
    if (_blankCodes.hasMatch(char)) return false;
    return extendedGlyphCell(char) == null;
  }

  /// What shows nothing: spaces, controls and the zero-width characters.
  static final RegExp _blankCodes = RegExp(
    r"^[\s\u0000-\u001F\u007F-\u009F\u00AD\u200B-\u200F\u2028-\u202E\u2060-\u206F\uFEFF]+$",
  );

  /// How many 5 px cells [char] takes: two for a wide (Chinese, Japanese,
  /// Korean) character in the system's font, else one.
  static int cellsOf(String char) {
    if (!usesSystemFont(char)) return 1;
    final code = char.runes.first;
    final wide =
        (code >= 0x1100 && code <= 0x115F) ||
        (code >= 0x2E80 && code <= 0xA4CF) ||
        (code >= 0xAC00 && code <= 0xD7A3) ||
        (code >= 0xF900 && code <= 0xFAFF) ||
        (code >= 0xFE30 && code <= 0xFE6F) ||
        (code >= 0xFF00 && code <= 0xFF60) ||
        (code >= 0xFFE0 && code <= 0xFFE6) ||
        (code >= 0x20000 && code <= 0x3FFFD);
    return wide ? 2 : 1;
  }

  static final Map<String, TextPainter> _systemTexts = {};

  /// [char] in the system's font (the bundled fallback fonts for what it
  /// lacks) as a white mask.
  static TextPainter _systemText(String char) {
    if (_systemTexts.length > 256) _systemTexts.clear();
    return _systemTexts[char] ??= TextPainter(
      text: TextSpan(
        text: char,
        style: const TextStyle(
          fontFamilyFallback: FallbackFonts.families,
          fontSize: 7,
          height: 1,
          color: ui.Color(0xFFFFFFFF),
        ),
      ),
      textDirection: ui.TextDirection.ltr,
    )..layout();
  }

  /// Draws [char] in the system's font, in the skin's text color, centered in
  /// as many cells as it takes.
  void _paintSystem(Canvas canvas, String char, Rect dst, Paint paint) {
    final cell = Rect.fromLTWH(
      dst.left,
      dst.top,
      dst.width * cellsOf(char),
      dst.height,
    );
    final glyph = _systemText(char);
    canvas
      ..save()
      ..clipRect(cell)
      ..saveLayer(cell, Paint());
    glyph.paint(
      canvas,
      Offset(
        cell.left + (cell.width - glyph.width) / 2,
        cell.top + (cell.height - glyph.height) / 2,
      ),
    );
    for (var y = 0; y < charHeight; y++) {
      canvas.drawRect(
        Rect.fromLTWH(cell.left, cell.top + y, cell.width, 1),
        Paint()
          ..color = palette.inkAt(y)
          ..blendMode = BlendMode.srcIn
          ..isAntiAlias = false,
      );
    }
    canvas
      ..restore()
      ..restore();
  }

  /// Whether the skin's own cells don't draw [char] as it is.
  static bool _needsExtended(String char) {
    if (char.isEmpty) return false;
    if (char.runes.length > 1) return true;
    final code = char.runes.first;
    if (code < 0x80) return !_inBasicSet(code);
    return plainEquivalent(char) == null;
  }

  /// Returns the source rect for [char], or a blank glyph for unknown input.
  Rect glyphRect(String char) {
    if (char.isEmpty) return const Rect.fromLTWH(150, 0, 5, 6);
    char = plainEquivalent(char) ?? char;
    final rect = _glyphCache[char] ?? _rectFor(char);
    _glyphCache[char] = rect;
    return rect;
  }

  /// Whether `text.bmp` has a cell for the ASCII [code].
  static bool _inBasicSet(int code) {
    if (code >= 0x41 && code <= 0x5A) return true;
    if (code >= 0x61 && code <= 0x7A) return true;
    if (code >= 0x30 && code <= 0x39) return true;
    return "\u0001.:()-'`!_+\\/[{<]}>~^&%,=\$#?*\"@".contains(
      String.fromCharCode(code),
    );
  }

  Rect _rectFor(String char) {
    final code = char.codeUnitAt(0);
    int c;
    int c2;
    if (code >= 0x41 && code <= 0x5A) {
      c = code - 0x41;
      c2 = 0;
    } else if (code >= 0x61 && code <= 0x7A) {
      c = code - 0x61;
      c2 = 0;
    } else {
      c = 10;
      c2 = 6;
      const row1 = <int, int>{
        0x01: 10, // \1 (blank)
        0x30: 0, 0x31: 1, 0x32: 2, 0x33: 3, 0x34: 4,
        0x35: 5, 0x36: 6, 0x37: 7, 0x38: 8, 0x39: 9,
        0x2E: 11, // .
        0x3A: 12, // :
        0x28: 13, // (
        0x29: 14, // )
        0x2D: 15, // -
        0x27: 16, // '
        0x60: 16, // `
        0x21: 17, // !
        0x5F: 18, // _
        0x2B: 19, // +
        0x5C: 20, // backslash
        0x2F: 21, // /
        0x5B: 22, 0x7B: 22, 0x3C: 22, // [ { <
        0x5D: 23, 0x7D: 23, 0x3E: 23, // ] } >
        0x7E: 24, 0x5E: 24, // ~ ^
        0x26: 25, // &
        0x25: 26, // %
        0x2C: 27, // ,
        0x3D: 28, // =
        0x24: 29, // $
        0x23: 30, // #
      };
      final mapped = row1[code];
      if (mapped != null) {
        c = mapped;
      } else if (code == 0x3F) {
        // ?
        c = 3;
        c2 = 12;
      } else if (code == 0x2A) {
        // *
        c = 4;
        c2 = 12;
      } else if (code == 0x22) {
        // "
        c = 26;
        c2 = 0;
      } else if (code == 0x40) {
        // @
        c = 27;
        c2 = 0;
      } else {
        c = 30;
        c2 = 0;
      }
    }
    return Rect.fromLTWH(c * 5.0, c2.toDouble(), 5, 6);
  }
}

/// Paints [text] left-to-right using the 5×6 text font, clipped to [clip].
class SkinText extends StatelessWidget {
  const SkinText({
    required this.font,
    required this.text,
    required this.clip,
    super.key,
    this.leadingWidth = 0,
  });

  final TextFont font;
  final String text;
  final Rect clip;

  /// Horizontal padding before the first glyph.
  final double leadingWidth;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: Size(clip.width, clip.height),
      painter: _SkinTextPainter(font, text, clip, leadingWidth),
    );
  }
}

class _SkinTextPainter extends CustomPainter {
  const _SkinTextPainter(this.font, this.text, this.clip, this.leadingWidth);

  final TextFont font;
  final String text;
  final Rect clip;
  final double leadingWidth;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.clipRect(clip);
    var x = clip.left + leadingWidth;
    final paint = Paint();
    for (final char in text.characters) {
      final dst = Rect.fromLTWH(
        x,
        clip.top,
        TextFont.charWidth,
        TextFont.charHeight,
      );
      font.paintGlyph(canvas, char, dst, paint);
      x += TextFont.charWidth * TextFont.cellsOf(char);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_SkinTextPainter oldDelegate) {
    return oldDelegate.text != text ||
        oldDelegate.clip != clip ||
        oldDelegate.leadingWidth != leadingWidth;
  }
}

const int _sheetColumns = 32;

Rect _cellRect(int cell) => Rect.fromLTWH(
  (cell % _sheetColumns) * extendedGlyphWidth.toDouble(),
  (cell ~/ _sheetColumns) * extendedGlyphHeight.toDouble(),
  extendedGlyphWidth.toDouble(),
  extendedGlyphHeight.toDouble(),
);

/// The extended glyphs on one sheet, in the grid of `text.bmp`'s cells, each
/// row of pixels in the skin's ink over its paper.
ui.Image _paintExtendedSheet(TextPalette palette) {
  final cells = extendedGlyphCells;
  final rows = (cells.length + _sheetColumns - 1) ~/ _sheetColumns;
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder);
  const width = _sheetColumns * extendedGlyphWidth;
  final height = rows * extendedGlyphHeight;
  final ink = [for (var y = 0; y < extendedGlyphHeight; y++) Path()];
  for (var cell = 0; cell < cells.length; cell++) {
    final origin = _cellRect(cell).topLeft;
    for (var y = 0; y < extendedGlyphHeight; y++) {
      final row = cells[cell][y];
      for (var x = 0; x < extendedGlyphWidth; x++) {
        if (row[x] == "#") {
          ink[y].addRect(Rect.fromLTWH(origin.dx + x, origin.dy + y, 1, 1));
        }
      }
    }
  }
  for (var y = 0; y < extendedGlyphHeight; y++) {
    final paper = Paint()
      ..color = palette.paperAt(y)
      ..isAntiAlias = false;
    for (var band = 0; band < rows; band++) {
      canvas.drawRect(
        Rect.fromLTWH(
          0,
          (band * extendedGlyphHeight + y).toDouble(),
          width.toDouble(),
          1,
        ),
        paper,
      );
    }
    canvas.drawPath(
      ink[y],
      Paint()
        ..color = palette.inkAt(y)
        ..isAntiAlias = false,
    );
  }
  final picture = recorder.endRecording();
  final image = picture.toImageSync(width, height);
  picture.dispose();
  return image;
}

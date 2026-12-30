import "package:flutter/painting.dart";

/// The colors of the website and its studio, as the stylesheet has them: a
/// plum-black page, a violet accent and amber for what needs a look.
abstract final class AmpedColors {
  // The site's.
  static const Color background = Color.fromRGBO(14, 11, 22, 1);
  static const Color text = Color.fromRGBO(238, 233, 247, 1);
  static const Color muted = Color.fromRGBO(157, 149, 179, 1);
  static const Color accent = Color.fromRGBO(139, 77, 255, 1);
  static const Color accentSoft = Color.fromRGBO(181, 140, 255, 1);
  static const Color accentSoftest = Color.fromRGBO(181, 140, 255, 0.55);
  static const Color hot = Color.fromRGBO(255, 178, 62, 1);

  /// A panel's fill and an outline, which are white over the page.
  static const Color card = Color.fromRGBO(255, 255, 255, 0.045);
  static const Color line = Color.fromRGBO(255, 255, 255, 0.09);

  // The studio's.

  /// The language reference's drawer.
  static const Color panel = Color.fromRGBO(21, 16, 33, 1);

  /// What went wrong: the error panel, an offending line, a failed status.
  static const Color bad = Color.fromRGBO(255, 107, 129, 1);

  /// The status line when the code loads.
  static const Color good = Color.fromRGBO(143, 224, 160, 1);

  /// Behind the code, the error's excerpt and the reference's code.
  static const Color code = Color.fromRGBO(9, 7, 16, 1);

  /// The outline of a button or field, and of the drawer and the dialog.
  static const Color controlLine = Color.fromRGBO(181, 140, 255, 0.35);
  static const Color overlayLine = Color.fromRGBO(181, 140, 255, 0.45);

  /// The part of a slider's track the thumb hasn't reached.
  static const Color track = Color.fromRGBO(255, 255, 255, 0.18);

  /// The outline of a field to type in.
  static const Color fieldLine = Color.fromRGBO(255, 255, 255, 0.18);

  /// Buttons and fields: at rest, under the pointer, and switched on.
  static const Color control = Color.fromRGBO(30, 24, 48, 1);
  static const Color controlHover = Color.fromRGBO(40, 31, 64, 1);
  static const Color controlOn = Color.fromRGBO(139, 77, 255, 0.28);

  /// A button and the menu it opens, while the menu is open: one color, so
  /// that the two read as one piece.
  static const Color menuOpen = Color.fromRGBO(61, 39, 106, 1);

  static const Color dialog = Color.fromRGBO(26, 21, 39, 1);
  static const Color backdrop = Color.fromRGBO(5, 3, 10, 0.72);
  static const Color banner = Color.fromRGBO(255, 178, 62, 0.1);
  static const Color dropZone = Color.fromRGBO(14, 11, 22, 0.6);

  static const Color errorPanel = Color.fromRGBO(24, 8, 18, 0.92);
  static const Color errorLine = Color.fromRGBO(255, 80, 110, 0.2);
  static const Color errorMark = Color.fromRGBO(255, 80, 110, 0.55);

  /// The editor: line numbers, the number of a line with an error, and the
  /// selection.
  static const Color lineNumber = Color.fromRGBO(109, 101, 133, 1);
  static const Color onBad = Color.fromRGBO(26, 7, 16, 1);
  static const Color selection = Color.fromRGBO(139, 77, 255, 0.4);

  /// The drawer's outline in the expanded layout: the page's faint line as
  /// it looks over the drawer's color, but solid.
  static const Color drawerLine = Color.fromRGBO(36, 33, 43, 1);

  /// [card] over the code's own black: what the bars of the editor are.
  static const Color cardOverPageSolid = Color.fromRGBO(
    17,
    14,
    24,
    1,
  );

  /// The colors of the code in the editor, by what each stretch of it is.
  static const Map<String, Color> syntax = {
    "comment": Color.fromRGBO(135, 127, 160, 1),
    "keyword": Color.fromRGBO(199, 155, 255, 1),
    "header": Color.fromRGBO(255, 178, 62, 1),
    "property": Color.fromRGBO(127, 212, 255, 1),
    "value": Color.fromRGBO(222, 216, 238, 1),
    "string": Color.fromRGBO(168, 224, 143, 1),
    "number": Color.fromRGBO(255, 213, 154, 1),
    "color": Color.fromRGBO(255, 213, 154, 1),
    "function": Color.fromRGBO(111, 188, 255, 1),
    "builtin": Color.fromRGBO(255, 158, 196, 1),
    "control": Color.fromRGBO(143, 240, 208, 1),
    "operator": Color.fromRGBO(180, 171, 205, 1),
    "docComment": Color.fromRGBO(150, 160, 205, 1),
    "constant": Color.fromRGBO(255, 178, 120, 1),
    "variable": Color.fromRGBO(222, 216, 238, 1),
    "parameter": Color.fromRGBO(255, 190, 170, 1),
    "type": Color.fromRGBO(120, 225, 225, 1),
    "tag": Color.fromRGBO(199, 155, 255, 1),
    "attribute": Color.fromRGBO(127, 212, 255, 1),
    "punctuation": Color.fromRGBO(150, 141, 175, 1),
  };
}

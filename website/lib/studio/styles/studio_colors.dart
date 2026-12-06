import 'package:jaspr/dom.dart';

/// The studio's colors, besides the site's own (`AppColors`).
abstract class StudioColors {
  /// The language reference's drawer.
  static const Color panel = Color.rgb(21, 16, 33);

  /// What went wrong: the error panel, an offending line, a failed status.
  static const Color bad = Color.rgb(255, 107, 129);

  /// The status line when the code loads.
  static const Color good = Color.rgb(143, 224, 160);

  /// Behind the code, the error's excerpt and the reference's code.
  static const Color code = Color.rgb(9, 7, 16);

  /// The outline of a button or field, and of the drawer and the dialog.
  static const Color controlLine = Color.rgba(181, 140, 255, 0.35);
  static const Color overlayLine = Color.rgba(181, 140, 255, 0.45);

  /// The part of a slider's track the thumb hasn't reached.
  static const Color track = Color.rgba(255, 255, 255, 0.18);

  /// The outline of a field to type in.
  static const Color fieldLine = Color.rgba(255, 255, 255, 0.18);

  /// Buttons and fields: at rest, under the pointer, and switched on.
  static const Color control = Color.rgb(30, 24, 48);
  static const Color controlHover = Color.rgb(40, 31, 64);
  static const Color controlOn = Color.rgba(139, 77, 255, 0.28);

  /// A button and the menu it opens, while the menu is open: one color, so
  /// that the two read as one piece.
  static const Color menuOpen = Color.rgb(61, 39, 106);

  static const Color dialog = Color.rgb(26, 21, 39);
  static const Color backdrop = Color.rgba(5, 3, 10, 0.72);
  static const Color banner = Color.rgba(255, 178, 62, 0.1);
  static const Color dropZone = Color.rgba(14, 11, 22, 0.6);

  static const Color errorPanel = Color.rgba(24, 8, 18, 0.92);
  static const Color errorLine = Color.rgba(255, 80, 110, 0.2);
  static const Color errorMark = Color.rgba(255, 80, 110, 0.55);

  /// The editor: line numbers, the line number of an error, and the selection.
  static const Color lineNumber = Color.rgb(109, 101, 133);
  static const Color onBad = Color.rgb(26, 7, 16);
  static const Color selection = Color.rgba(139, 77, 255, 0.4);
  static const Color caret = Color.rgb(255, 255, 255);
}

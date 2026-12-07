import "dart:ui";

import "colors.dart";

/// The style's colors for a given surface and accent: the website's own
/// (see [AmpedColors]) are [site]; the app's windows derive theirs from the
/// skin, so the shapes and weights are the site's and the colors the
/// skin's.
class AmpedPalette {
  const AmpedPalette({
    required this.background,
    required this.text,
    required this.muted,
    required this.accent,
    required this.accentSoft,
    required this.card,
    required this.line,
    required this.control,
    required this.controlHover,
    required this.controlOn,
    required this.controlLine,
    required this.overlayLine,
    required this.fieldLine,
    required this.dialog,
    required this.panel,
    required this.bad,
  });

  /// The colors of the website.
  static const AmpedPalette site = AmpedPalette(
    background: AmpedColors.background,
    text: AmpedColors.text,
    muted: AmpedColors.muted,
    accent: AmpedColors.accent,
    accentSoft: AmpedColors.accentSoft,
    card: AmpedColors.card,
    line: AmpedColors.line,
    control: AmpedColors.control,
    controlHover: AmpedColors.controlHover,
    controlOn: AmpedColors.controlOn,
    controlLine: AmpedColors.controlLine,
    overlayLine: AmpedColors.overlayLine,
    fieldLine: AmpedColors.fieldLine,
    dialog: AmpedColors.dialog,
    panel: AmpedColors.panel,
    bad: AmpedColors.bad,
  );

  /// The same style on [surface] (a dark color), with [accent] in the
  /// place of the site's violet and [text] on it.
  factory AmpedPalette.derive({
    required Color surface,
    required Color accent,
    required Color text,
    required Color muted,
  }) {
    Color toward(Color from, Color to, double amount) =>
        Color.lerp(from, to, amount)!;
    const white = Color(0xFFFFFFFF);
    final soft = toward(accent, white, 0.35);
    return AmpedPalette(
      background: surface,
      text: text,
      muted: muted,
      accent: accent,
      accentSoft: soft,
      card: const Color(0x0BFFFFFF),
      line: const Color(0x17FFFFFF),
      control: toward(surface, accent, 0.12),
      controlHover: toward(surface, accent, 0.2),
      controlOn: accent.withValues(alpha: 0.28),
      controlLine: soft.withValues(alpha: 0.35),
      overlayLine: soft.withValues(alpha: 0.45),
      fieldLine: const Color(0x2EFFFFFF),
      dialog: toward(surface, accent, 0.07),
      panel: toward(surface, accent, 0.04),
      bad: AmpedColors.bad,
    );
  }

  final Color background;
  final Color text;
  final Color muted;
  final Color accent;
  final Color accentSoft;

  /// A panel's fill and outline, which are white over the page.
  final Color card;
  final Color line;

  /// Buttons and fields: at rest, under the pointer and switched on.
  final Color control;
  final Color controlHover;
  final Color controlOn;
  final Color controlLine;

  /// The outline of a drawer, a menu or a dialog.
  final Color overlayLine;

  /// The outline of a field to type in.
  final Color fieldLine;
  final Color dialog;
  final Color panel;

  /// What went wrong.
  final Color bad;
}

import "package:amped_theme/amped_theme.dart";
import "package:material_ui/material_ui.dart";

/// Whether the home widgets wear Amped's colors, the system's, or are drawn
/// with the current skin's own pictures.
enum HomeWidgetStyle { amped, system, skin }

/// Where the chosen [HomeWidgetStyle] is saved.
const String homeWidgetStyleKey = "amped.homeWidgetStyle";

/// The style [saved] names; [HomeWidgetStyle.amped] when it names none.
HomeWidgetStyle homeWidgetStyleFrom(String? saved) =>
    HomeWidgetStyle.values.asNameMap()[saved] ?? HomeWidgetStyle.amped;

/// The colors of the home widgets in Amped's own styles.
@immutable
class HomeWidgetColors {
  const HomeWidgetColors._({
    required this.background,
    required this.text,
    required this.accent,
    required this.onBackdrop,
  });

  /// [background], [text] and [accent], with whatever would not read on the
  /// background replaced.
  factory HomeWidgetColors.readable({
    required Color background,
    required Color text,
    required Color accent,
  }) {
    const black = Color(0xFF000000);
    const white = Color(0xFFFFFFFF);
    final readable = AmpedPalette.contrastOf(text, background) >= 4.5
        ? text
        : AmpedPalette.contrastOf(white, background) >=
              AmpedPalette.contrastOf(black, background)
        ? white
        : black;
    return HomeWidgetColors._(
      background: background,
      text: readable,
      accent: AmpedPalette.contrastOf(accent, background) >= 3
          ? accent
          : readable,
      onBackdrop: AmpedPalette.legible(accent, black, 3),
    );
  }

  final Color background;
  final Color text;
  final Color accent;

  /// The accent over the darkened cover.
  final Color onBackdrop;

  /// Each color as an ARGB number.
  Map<String, Object?> toJson() => {
    "background": background.toARGB32(),
    "text": text.toARGB32(),
    "accent": accent.toARGB32(),
    "onBackdrop": onBackdrop.toARGB32(),
  };

  @override
  bool operator ==(Object other) =>
      other is HomeWidgetColors &&
      other.background == background &&
      other.text == text &&
      other.accent == accent &&
      other.onBackdrop == onBackdrop;

  @override
  int get hashCode => Object.hash(background, text, accent, onBackdrop);
}

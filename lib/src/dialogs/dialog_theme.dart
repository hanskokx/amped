import "package:amped_classic_skin/amped_classic_skin.dart" show PlEditConfig;
import "package:amped_skin/amped_skin.dart" show baseSkinName, skinColorHasHue;
import "package:amped_theme/amped_theme.dart";
import "package:amped_wasabi/amped_wasabi.dart" show wasabiLegible;
import "package:material_ui/material_ui.dart";

/// The app icon's colors, which the app's own windows wear when the skin has
/// none to give them.
abstract final class AppIconColors {
  /// The darkest plum of the icon's background.
  static const background = Color(0xFF1E1125);

  /// The mauve at the light end of the icon's background gradient.
  static const mauve = Color(0xFF90648E);

  /// [mauve] light enough for text and buttons on a dark surface, and as
  /// muted. The generated scheme's own is much brighter.
  static const accent = Color(0xFFC9A0C7);
}

/// [dialogTheme] for the skin named [skinName]: its list [colors] (a classic
/// skin's playlist editor colors). The accent is a modern skin's
/// [modernAccent], else the [artworkAccent] a classic skin has when its
/// selection color is a gray, else the selection color. The desktop app's own
/// windows and the phone and tablet app both take their theme from here.
ThemeData skinTheme({
  required String skinName,
  required PlEditConfig colors,
  Color? modernAccent,
  Color? artworkAccent,
}) => dialogTheme(
  background: colors.normalBg,
  accent: modernAccent ?? artworkAccent ?? colors.selectedBg,
  accentFromArtwork: modernAccent == null && artworkAccent != null,
  defaultSkin: skinName == baseSkinName,
);

/// The Material theme of the app's own windows: the skin's [accent] on its
/// list [background], and the app icon's colors for the [defaultSkin] or an
/// [accent] without a hue. An [accentFromArtwork] was picked for its color, so
/// it is kept however muted.
ThemeData dialogTheme({
  required Color background,
  required Color accent,
  bool defaultSkin = false,
  bool accentFromArtwork = false,
}) {
  // A black, white or gray accent has no hue: a scheme seeded with one gets
  // an arbitrary one (black gives pink).
  final iconAccent =
      defaultSkin || !(accentFromArtwork || skinColorHasHue(accent));
  // The skin's hue on a dark surface: a skin's list can be any brightness,
  // and the text of these windows is light.
  final list = HSLColor.fromColor(background);
  final surface = defaultSkin
      ? AppIconColors.background
      // Opaque: some skins leave their list's background clear.
      : list
            .withAlpha(1)
            .withLightness(list.lightness.clamp(0.0, 0.16))
            .withSaturation(list.saturation.clamp(0.0, 0.4))
            .toColor();
  final base = ColorScheme.fromSeed(
    seedColor: iconAccent ? AppIconColors.mauve : accent,
    brightness: Brightness.dark,
  );
  // Whatever the skin's colors, text and accents read on the surface.
  final primary = wasabiLegible(
    iconAccent ? AppIconColors.accent : base.primary,
    surface,
    minContrast: 3,
  );
  final scheme = base.copyWith(
    surface: surface,
    onSurface: wasabiLegible(base.onSurface, surface),
    onSurfaceVariant: wasabiLegible(base.onSurfaceVariant, surface),
    primary: primary,
    onPrimary: wasabiLegible(base.onPrimary, primary),
  );
  // The site's styling, in the skin's colors.
  return ampedTheme(
    scheme: scheme,
    palette: AmpedPalette.derive(
      surface: surface,
      accent: primary,
      text: scheme.onSurface,
      muted: scheme.onSurfaceVariant,
    ),
  );
}

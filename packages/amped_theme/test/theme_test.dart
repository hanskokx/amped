import "package:amped_theme/amped_theme.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";

void main() {
  test("the site's palette is the site's colors", () {
    expect(AmpedPalette.site.accent, AmpedColors.accent);
    expect(AmpedPalette.site.background, AmpedColors.background);
  });

  test("a derived palette takes the skin's surface and accent", () {
    const surface = Color(0xFF101820);
    const accent = Color(0xFF2A9D8F);
    final palette = AmpedPalette.derive(
      surface: surface,
      accent: accent,
      text: const Color(0xFFFFFFFF),
      muted: const Color(0xFFAAAAAA),
    );
    expect(palette.background, surface);
    expect(palette.accent, accent);
    expect(palette.control, isNot(surface));
    expect(palette.controlOn.a, lessThan(1));
  });

  test("the theme is the style in the given colors", () {
    final scheme = ColorScheme.fromSeed(
      seedColor: const Color(0xFF2A9D8F),
      brightness: Brightness.dark,
    );
    final theme = ampedTheme(scheme: scheme, palette: AmpedPalette.site);
    expect(theme.colorScheme, scheme);
    expect(theme.textTheme.bodyMedium?.fontFamily, contains("Inter"));
    expect(theme.cardTheme.shape, isA<RoundedRectangleBorder>());
  });
}

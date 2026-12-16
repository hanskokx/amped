import "package:amped_theme/amped_theme.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";

void main() {
  test("rem scales the site's 16 pixel text", () {
    final style = AmpedText.rem(
      1.5,
      color: const Color(0xFF123456),
      weight: FontWeight.w700,
      height: 2,
    );
    expect(style.fontSize, 24);
    expect(style.color, const Color(0xFF123456));
    expect(style.fontWeight, FontWeight.w700);
    expect(style.height, 2);
    expect(AmpedText.rem(1).height, AmpedText.base.height);
  });

  test("code is set in the mono family on a pixel line height", () {
    final style = AmpedText.code(size: 10, lineHeight: 15);
    expect(style.fontFamily, contains("JetBrainsMono"));
    expect(style.height, 1.5);
    expect(AmpedText.code().height, 1.5);
    expect(
      AmpedText.code(color: const Color(0xFF000000)).color,
      const Color(0xFF000000),
    );
  });

  test("the palette's own colors drive the theme", () {
    final palette = AmpedPalette.derive(
      surface: const Color(0xFF202020),
      accent: const Color(0xFFFF0000),
      text: const Color(0xFFFFFFFF),
      muted: const Color(0xFF999999),
    );
    final theme = ampedTheme(
      scheme: ColorScheme.fromSeed(
        seedColor: const Color(0xFFFF0000),
        brightness: Brightness.dark,
      ),
      palette: palette,
    );
    expect(theme.scaffoldBackgroundColor, palette.background);
    expect(theme.dividerColor, palette.line);
    expect(theme.dialogTheme.backgroundColor, palette.dialog);
    expect(theme.cardTheme.color, palette.card);
    expect(theme.popupMenuTheme.color, palette.dialog);
  });
}

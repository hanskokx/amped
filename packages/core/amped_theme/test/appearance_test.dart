import "package:amped_storage/amped_storage.dart";
import "package:amped_theme/amped_theme.dart";
import "package:arcane_framework/arcane_framework.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test("dark violet is the site's colors", () {
    final palette = AmpedPalette.tinted(Brightness.dark, AmpedColors.accent);
    expect(palette, same(AmpedPalette.site));
  });

  for (final tint in AmpedTint.values.where((tint) => tint.color != null)) {
    for (final brightness in Brightness.values) {
      test("${tint.name} reads in ${brightness.name}", () {
        final palette = AmpedPalette.tinted(brightness, tint.color!);
        double contrast(Color color) =>
            AmpedPalette.contrastOf(color, palette.background);
        expect(contrast(palette.text), greaterThanOrEqualTo(4.5));
        expect(contrast(palette.muted), greaterThanOrEqualTo(4.5));
        expect(contrast(palette.accentSoft), greaterThanOrEqualTo(4.5));
        expect(contrast(palette.accent), greaterThanOrEqualTo(3));
      });
    }
  }

  test("saved choices come back, and unknown ones are the defaults", () async {
    final store = MemoryKeyValueStore();
    AppearanceService(store)
      ..setMode(ThemeMode.light)
      ..setTint(AmpedTint.teal);
    final again = AppearanceService(store);
    expect(again.mode, ThemeMode.light);
    expect(again.tint, AmpedTint.teal);
    await store.setString(AppearanceService.modeKey, "sepia");
    await store.setString(AppearanceService.tintKey, "plaid");
    final unknown = AppearanceService(store);
    expect(unknown.mode, ThemeMode.system);
    expect(unknown.tint, AmpedTint.violet);
  });

  test("a gray skin accent gives violet, a colored one tints", () {
    final appearance = AppearanceService(MemoryKeyValueStore())
      ..setTint(AmpedTint.skin);
    expect(appearance.color, AmpedColors.accent);
    appearance.setSkinColors(accent: const Color(0xFF222222));
    expect(appearance.color, AmpedColors.accent);
    appearance.setSkinColors(accent: const Color(0xFF00AA44));
    expect(appearance.color, const Color(0xFF00AA44));
    expect(
      Arcane.theme.dark.colorScheme.primary,
      AmpedPalette.tinted(Brightness.dark, const Color(0xFF00AA44)).accentSoft,
    );
  });

  test("Match skin writes in the skin's text color", () {
    const blue = Color(0xFF00A0E8);
    final appearance = AppearanceService(MemoryKeyValueStore())
      ..setSkinColors(accent: const Color(0xFF00AA44), text: blue);
    expect(appearance.textColor, isNull);
    appearance.setTint(AmpedTint.skin);
    expect(appearance.textColor, blue);
    // It highlights with that color too, not the skin's selection color.
    expect(appearance.color, blue);
    for (final brightness in Brightness.values) {
      final palette = AmpedPalette.tinted(
        brightness,
        appearance.color,
        text: appearance.textColor,
      );
      for (final color in [palette.text, palette.muted]) {
        expect(
          AmpedPalette.contrastOf(color, palette.background),
          greaterThanOrEqualTo(4.5),
        );
        expect(
          HSLColor.fromColor(color).hue,
          closeTo(HSLColor.fromColor(blue).hue, 15),
        );
      }
    }
    final gray = AmpedPalette.tinted(
      Brightness.dark,
      AmpedColors.accent,
      text: const Color(0xFFCCCCCC),
    );
    expect(gray, same(AmpedPalette.site));
  });

  testWidgets("a saved mode outlasts ArcaneApp following the system", (
    tester,
  ) async {
    final store = MemoryKeyValueStore();
    await store.setString(AppearanceService.modeKey, "light");
    final appearance = AppearanceService(store);
    await tester.pumpWidget(
      ArcaneApp(
        builder: (_, _) => AppearanceScope(
          appearance: appearance,
          builder: (_, light, dark, mode) => MaterialApp(
            theme: light,
            darkTheme: dark,
            themeMode: mode,
            home: const SizedBox(),
          ),
        ),
      ),
    );
    await tester.pump();
    expect(Arcane.theme.currentThemeMode, ThemeMode.light);
    expect(Arcane.theme.isFollowingSystemTheme, isFalse);
    expect(
      Theme.of(tester.element(find.byType(SizedBox))).brightness,
      Brightness.light,
    );
  });
}

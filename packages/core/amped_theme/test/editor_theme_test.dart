import "package:amped_storage/amped_storage.dart";
import "package:amped_theme/amped_theme.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";

void main() {
  test("every built-in colors all that Amped's own colors do", () {
    for (final theme in EditorTheme.builtIn) {
      final palette = theme.apply(
        theme.brightness == Brightness.dark
            ? AmpedPalette.site
            : AmpedPalette.light,
      );
      expect(
        palette.syntax.keys,
        containsAll(AmpedPalette.site.syntax.keys),
        reason: theme.name,
      );
      expect(
        AmpedPalette.contrastOf(palette.text, palette.background),
        greaterThan(3),
        reason: theme.name,
      );
    }
  });

  test("Kabukicho sets its own colors and styles, and is credited", () {
    final theme = EditorTheme.builtIn.firstWhere((t) => t.id == "kabukicho");
    final palette = theme.apply(AmpedPalette.site);
    expect(palette.background, const Color(0xFF1F1529));
    expect(palette.syntaxStyle("control")?.color, const Color(0xFFF92AAD));
    expect(palette.syntaxStyle("control")?.fontWeight, FontWeight.bold);
    expect(palette.syntaxStyle("comment")?.fontStyle, FontStyle.italic);
    expect(theme.credit, "Victoria Drake");
    expect(theme.link, "https://github.com/victoriadrake/kabukicho-vscode");
  });

  test("each brightness keeps its own theme", () async {
    final store = MemoryKeyValueStore();
    final settings = StudioSettings(store);
    var changes = 0;
    settings.addListener(() => changes++);
    expect(settings.brightness, ThemeMode.system);
    expect(settings.themeFor(Brightness.dark), isNull);
    await settings.setBrightness(ThemeMode.light);
    await settings.setTheme(Brightness.dark, "darcula");
    await settings.setTheme(Brightness.light, "solarized-light");
    expect(changes, 3);
    final again = StudioSettings(store);
    expect(again.brightness, ThemeMode.light);
    expect(again.themeFor(Brightness.dark)?.name, "Darcula");
    expect(again.themeFor(Brightness.light)?.name, "Solarized Light");
    // A theme of the other brightness, or one that is gone, is Amped's.
    await again.setTheme(Brightness.light, "darcula");
    expect(again.themeFor(Brightness.light), isNull);
  });

  testWidgets("the code area takes the theme of its brightness", (
    tester,
  ) async {
    final settings = StudioSettings.shared = StudioSettings(
      MemoryKeyValueStore(),
    );
    addTearDown(() => StudioSettings.shared = null);
    late AmpedPalette seen;
    await tester.pumpWidget(
      MaterialApp(
        theme: ampedThemeData(
          brightness: Brightness.dark,
          tint: AmpedColors.accent,
        ),
        home: EditorThemeScope(
          child: Builder(
            builder: (context) {
              seen = context.amped;
              return const SizedBox();
            },
          ),
        ),
      ),
    );
    expect(seen.background, AmpedPalette.site.background);
    await settings.setTheme(Brightness.dark, "kabukicho");
    await tester.pump();
    expect(seen.background, const Color(0xFF1F1529));
  });
}

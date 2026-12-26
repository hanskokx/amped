import "package:amped_preferences/src/contracts/preference_item.dart";
import "package:amped_preferences/src/widgets/theme_modes_row.dart";
import "package:amped_theme/amped_theme.dart";
import "package:flutter/rendering.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";

void main() {
  testWidgets("the preview's bars stay in the tint to their tops", (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(
          extensions: [
            AmpedPalette.tinted(Brightness.dark, const Color(0xFF3070F0)),
          ],
        ),
        home: Scaffold(
          body: RepaintBoundary(
            key: const Key("row"),
            child: PreferenceThemeModesRow(
              PreferenceThemeModes(
                id: "mode",
                label: "Theme",
                value: ThemeMode.dark,
                labelOf: (mode) => mode.name,
                onChanged: (_) {},
              ),
            ),
          ),
        ),
      ),
    );
    final boundary = tester.renderObject<RenderRepaintBoundary>(
      find.byKey(const Key("row")),
    );
    final paint = find
        .descendant(
          of: find.byKey(const ValueKey(("themeMode", "dark"))),
          matching: find.byType(CustomPaint),
        )
        .last;
    final origin =
        tester.getTopLeft(paint) -
        tester.getTopLeft(
          find.byKey(const Key("row")),
        );
    await tester.runAsync(() async {
      final image = await boundary.toImage();
      final bytes = (await image.toByteData())!;
      // The top of the tallest bar, the third of ten.
      final x = (origin.dx + 9 + 2.5 * 6.2).round();
      final y = (origin.dy + 10).round();
      final at = (y * image.width + x) * 4;
      final red = bytes.getUint8(at);
      final blue = bytes.getUint8(at + 2);
      expect(blue, greaterThan(red));
      image.dispose();
    });
  });
}

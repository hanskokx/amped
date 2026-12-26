import "package:amped_general_preferences/src/generated/general_preferences_localizations.dart";
import "package:amped_general_preferences/src/widgets/tint_color_dialog.dart";
import "package:amped_l10n/amped_l10n.dart";
import "package:amped_platform_ui/amped_platform_ui.dart";
import "package:amped_shared_ui/design.dart" show ColorWheel;
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";

void main() {
  for (final look in PlatformLook.values) {
    for (final brightness in [0.0, 0.05, 0.5]) {
      testWidgets(
        "${look.name} keeps a brightness of $brightness through the wheel",
        (tester) async {
          final l10n = lookupGeneralPreferencesLocalizations(
            const Locale("en"),
          );
          await tester.pumpWidget(
            MaterialApp(
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              home: PlatformLookScope(
                look: look,
                child: Scaffold(
                  body: TintColorDialog(
                    initial: const Color(0xFF98FFC7),
                    l10n: l10n,
                  ),
                ),
              ),
            ),
          );
          await tester.pump(const Duration(milliseconds: 500));
          double value() =>
              tester.widget<ColorWheel>(find.byType(ColorWheel)).color.value;
          // The slider as a person works it, then exactly where the test asks.
          await tester.drag(find.byType(PlatformSlider), const Offset(-60, 0));
          await tester.pump(const Duration(milliseconds: 500));
          final dragged = value();
          expect(dragged, lessThan(1));
          await tester.tapAt(
            tester.getCenter(find.byType(ColorWheel)) + const Offset(20, -40),
          );
          await tester.pump(const Duration(milliseconds: 500));
          expect(value(), closeTo(dragged, 0.001));
          tester.widget<PlatformSlider>(find.byType(PlatformSlider)).onChanged!(
            brightness,
          );
          await tester.pump();
          final wheel = tester.getCenter(find.byType(ColorWheel));
          await tester.tapAt(wheel + const Offset(40, 30));
          await tester.pump(const Duration(milliseconds: 500));
          expect(value(), closeTo(brightness, 0.001));
          await tester.dragFrom(wheel, const Offset(-50, 20));
          await tester.pump(const Duration(milliseconds: 500));
          expect(value(), closeTo(brightness, 0.001));
        },
      );
    }
  }
}

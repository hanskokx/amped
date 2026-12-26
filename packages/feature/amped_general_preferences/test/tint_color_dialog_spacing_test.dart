import "package:amped_general_preferences/src/generated/general_preferences_localizations.dart";
import "package:amped_general_preferences/src/widgets/tint_color_dialog.dart";
import "package:amped_l10n/amped_l10n.dart";
import "package:amped_platform_ui/amped_platform_ui.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";

void main() {
  for (final look in PlatformLook.values) {
    testWidgets("${look.name} keeps the brightness slider off its label", (
      tester,
    ) async {
      final l10n = lookupGeneralPreferencesLocalizations(const Locale("en"));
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
      expect(
        tester.getRect(find.byType(PlatformSlider)).left -
            tester.getRect(find.text(l10n.tintBrightness)).right,
        greaterThanOrEqualTo(12),
      );
      expect(tester.takeException(), isNull);
    });
  }
}

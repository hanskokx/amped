import "package:amped_general_preferences/amped_general_preferences.dart";
import "package:amped_l10n/amped_l10n.dart";
import "package:amped_storage/amped_storage.dart";
import "package:amped_theme/amped_theme.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";

void main() {
  testWidgets("picking a theme and a tint saves them", (tester) async {
    // Tall enough for the whole page.
    tester.view.physicalSize = const Size(800, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final appearance = AppearanceService(MemoryKeyValueStore());
    final spec = generalPageSpec(appearance: appearance);
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: Builder(
            builder: (context) => spec.builder(context, active: true),
          ),
        ),
      ),
    );

    await tester.tap(find.text("Light"));
    await tester.pump();
    expect(appearance.mode, ThemeMode.light);

    await tester.tap(find.text("Auto"));
    await tester.pump();
    expect(appearance.mode, ThemeMode.system);

    await tester.tap(find.byKey(const ValueKey(("swatch", "teal"))));
    await tester.pump();
    expect(appearance.tint, AmpedTint.teal);
    expect(find.text("Teal"), findsOneWidget);

    await tester.tap(find.text("Match the skin"));
    await tester.pump();
    expect(appearance.tint, AmpedTint.skin);
    // The colors are only there to choose from when the tint is your own.
    expect(find.byKey(const ValueKey(("swatch", "teal"))), findsNothing);

    await tester.tap(find.text("Match the system"));
    await tester.pump();
    expect(appearance.tint, AmpedTint.system);

    // Back to your own goes back to the color there was.
    await tester.tap(find.text("Choose my own"));
    await tester.pump();
    expect(appearance.tint, AmpedTint.teal);

    await tester.tap(find.byKey(const ValueKey(("swatch", "custom"))));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(EditableText), "#1a2b3c");
    await tester.tap(find.text("OK"));
    await tester.pumpAndSettle();
    expect(appearance.tint, AmpedTint.custom);
    expect(appearance.customColor, const Color(0xFF1A2B3C));
    expect(appearance.color, const Color(0xFF1A2B3C));
  });

  Future<AppearanceService> open(WidgetTester tester) async {
    final appearance = AppearanceService(MemoryKeyValueStore());
    final spec = generalPageSpec(appearance: appearance);
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: Builder(
            builder: (context) => spec.builder(context, active: true),
          ),
        ),
      ),
    );
    return appearance;
  }

  testWidgets(
    "iOS has no system tint to match",
    (tester) async {
      await open(tester);
      expect(find.text("Match the skin"), findsOneWidget);
      expect(find.text("Match the system"), findsNothing);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.iOS),
  );
}

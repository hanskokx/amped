import "package:amped_general_preferences/amped_general_preferences.dart";
import "package:amped_l10n/amped_l10n.dart";
import "package:amped_storage/amped_storage.dart";
import "package:amped_theme/amped_theme.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";

void main() {
  testWidgets("the studios' brightness and themes are picked and credited", (
    tester,
  ) async {
    tester.view.physicalSize = const Size(900, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final settings = StudioSettings(MemoryKeyValueStore());
    final opened = <Uri>[];
    final spec = studioPageSpec(settings: settings, open: opened.add);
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
    expect(find.text("Match Amped"), findsOneWidget);
    await tester.tap(find.text("Light"));
    await tester.pumpAndSettle();
    expect(settings.brightness, ThemeMode.light);

    expect(find.textContaining("Victoria Drake"), findsNothing);
    await tester.tap(find.text("Kabukichō"));
    await tester.pumpAndSettle();
    expect(settings.themeId(Brightness.dark), "kabukicho");
    await tester.tap(find.textContaining("Victoria Drake"));
    await tester.pumpAndSettle();
    expect(opened.single.toString(), contains("kabukicho-vscode"));
    await tester.tap(find.text("Solarized Light"));
    await tester.pumpAndSettle();
    expect(settings.themeId(Brightness.light), "solarized-light");
  });
}

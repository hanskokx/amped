import "package:amped_general_preferences/amped_general_preferences.dart";
import "package:amped_l10n/amped_l10n.dart";
import "package:amped_preferences/amped_preferences.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";

void main() {
  testWidgets("both actions call back, restoring says it overwrites", (
    tester,
  ) async {
    var backedUp = 0;
    var restored = 0;
    final spec = backupPageSpec(
      onBackUp: () => backedUp++,
      onRestore: () => restored++,
    );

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

    expect(find.text("Overwrites your current settings."), findsOneWidget);
    await tester.tap(find.text("Back up…"));
    await tester.tap(find.text("Restore…"));
    expect([backedUp, restored], [1, 1]);

    final english = await AppLocalizations.delegate.load(const Locale("en"));
    expect(spec.page, backupPage);
    expect(spec.title(english), "Backup and restore");
    final groups = backupPreferences(
      onBackUp: () {},
      onRestore: () {},
      localizations: english,
    );
    expect(
      groups.single.items.whereType<PreferenceAction>().map((item) => item.id),
      ["backUp", "restore"],
    );
  });
}

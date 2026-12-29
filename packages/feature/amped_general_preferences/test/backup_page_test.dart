import "package:amped_backup/amped_backup.dart";
import "package:amped_general_preferences/amped_general_preferences.dart";
import "package:amped_l10n/amped_l10n.dart";
import "package:amped_platform_ui/amped_platform_ui.dart";
import "package:amped_storage/amped_storage.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";

void main() {
  testWidgets("both actions call back, restoring says it overwrites", (
    tester,
  ) async {
    var backedUp = 0;
    var restored = 0;
    final settings = BackupSettings(MemoryKeyValueStore());
    final spec = backupPageSpec(
      settings: settings,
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
    PlatformCheckboxListTile box(String label) => tester.widget(
      find.ancestor(
        of: find.text(label),
        matching: find.byType(PlatformCheckboxListTile),
      ),
    );
    // With every skin going, the one that is on goes too.
    expect(box("Include all installed skins").value, isTrue);
    expect(box("Include current skin").value, isTrue);
    expect(box("Include current skin").onChanged, isNull);

    await settings.setCurrentSkin(value: false);
    await tester.tap(find.text("Include all installed skins"));
    await tester.pump();
    expect(settings.allSkins, isFalse);
    expect(box("Include current skin").value, isFalse);

    await tester.tap(find.text("Include current skin"));
    await tester.pump();
    expect(settings.currentSkin, isTrue);
    await tester.tap(find.text("Back up…"));
    await tester.tap(find.text("Restore…"));
    expect([backedUp, restored], [1, 1]);

    final english = await AppLocalizations.delegate.load(const Locale("en"));
    expect(spec.page, backupPage);
    expect(spec.title(english), "Backup and restore");
    final groups = backupPreferences(
      settings: settings,
      onBackUp: () {},
      onRestore: () {},
      localizations: english,
    );
    expect(
      groups.expand((group) => group.items).map((item) => item.id),
      ["allSkins", "currentSkin", "backUp", "restore"],
    );
  });
}

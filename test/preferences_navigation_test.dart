import "package:amped/src/app/shared_localizations.dart";
import "package:amped/src/features/preferences/preferences_navigation.dart";
import "package:amped/src/features/preferences/screens/preferences_sidebar.dart";
import "package:amped_l10n/amped_l10n.dart";
import "package:amped_remote_sources/amped_remote_sources.dart";
import "package:amped_skins/amped_skins.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";

import "preferences_test_registry.dart";

void main() {
  test("starts on Skins > Installed and remembers visited pages", () {
    final navigation = PreferencesNavigation();

    expect(navigation.page, skinsInstalledPreferences);
    expect(navigation.hasVisited(skinsInstalledPreferences), isTrue);
    expect(navigation.hasVisited(mediaSourcesPreferences), isFalse);

    navigation.select(mediaSourcesPreferences);

    expect(navigation.page, mediaSourcesPreferences);
    expect(navigation.hasVisited(mediaSourcesPreferences), isTrue);
  });

  testWidgets(
    "the selected Preferences page survives the inspector remount",
    (tester) async {
      final navigation = PreferencesNavigation();
      await tester.pumpWidget(
        WidgetsApp(
          color: const Color(0xFF000000),
          localizationsDelegates: sharedLocalizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          builder: (context, _) => Material(
            child: PreferencesSidebar(
              navigation: navigation,
              registry: testPreferencePages(),
            ),
          ),
        ),
      );

      await tester.tap(find.text("Media Sources"));
      await tester.pump();
      expect(navigation.page, mediaSourcesPreferences);
      expect(_selectedTile(tester, "Media Sources"), isTrue);

      // WidgetsApp wraps its subtree in a WidgetInspector when this flips,
      // remounting everything and throwing away local State.
      WidgetsBinding.instance.debugShowWidgetInspectorOverride = true;
      addTearDown(
        () => WidgetsBinding.instance.debugShowWidgetInspectorOverride = false,
      );
      await tester.pump();

      expect(navigation.page, mediaSourcesPreferences);
      expect(_selectedTile(tester, "Media Sources"), isTrue);
    },
  );
}

bool _selectedTile(WidgetTester tester, String label) {
  final tile = tester.widget<ListTile>(find.widgetWithText(ListTile, label));
  return tile.selected;
}

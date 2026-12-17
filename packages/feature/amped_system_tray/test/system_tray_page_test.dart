import "package:amped_l10n/amped_l10n.dart";
import "package:amped_preferences/amped_preferences.dart";
import "package:amped_storage/amped_storage.dart";
import "package:amped_system_tray/amped_system_tray.dart";
import "package:amped_system_tray/src/generated/system_tray_localizations.dart";
import "package:amped_system_tray/src/screens/system_tray_page.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";

void main() {
  final l = lookupSystemTrayLocalizations(const Locale("en"));
  final app = lookupAppLocalizations(const Locale("en"));

  Future<void> pump(
    WidgetTester tester, {
    SystemTrayState state = const SystemTrayState(),
    ValueChanged<TrayMode>? onMode,
    ValueChanged<TrayMiniPlayerPrefs>? onMini,
  }) => tester.pumpWidget(
    MaterialApp(
      localizationsDelegates: SystemTrayLocalizations.localizationsDelegates,
      home: Scaffold(
        body: ListView(
          children: [
            for (final group in trayPreferences(
              state: state,
              onModeChanged: onMode ?? (_) {},
              onMiniPlayerChanged: onMini ?? (_) {},
              localizations: l,
            ))
              PreferencesGroupView(group: group),
          ],
        ),
      ),
    ),
  );

  testWidgets("the modes are radios, each with its own icon and a hint", (
    tester,
  ) async {
    await pump(tester);

    final radios = find.byType(RadioListTile<Object?>);
    expect(radios, findsNWidgets(TrayMode.available.length));
    expect(find.text(l.trayModeOffHint), findsOneWidget);
    expect(find.byIcon(Icons.power_settings_new), findsOneWidget);
    expect(find.byIcon(Icons.visibility_off_outlined), findsOneWidget);
    expect(
      tester.widget<RadioListTile<Object?>>(radios.first).selected,
      isTrue,
    );
  });

  testWidgets("picking a mode reports it", (tester) async {
    TrayMode? picked;
    await pump(tester, onMode: (mode) => picked = mode);

    await tester.tap(find.text(l.trayModeOffHint));
    expect(picked, TrayMode.off);
  });

  testWidgets("the album art and progress rows are set in under the "
      "mini-player row", (tester) async {
    await pump(tester);

    final parent = tester.getTopLeft(find.text(l.trayMiniPlayerShow)).dx;
    expect(
      tester.getTopLeft(find.text(l.trayMiniPlayerArtwork)).dx - parent,
      24,
    );
    expect(
      tester.getTopLeft(find.text(l.trayMiniPlayerProgress)).dx - parent,
      24,
    );
  });

  testWidgets("with the mini-player off its two options cannot be changed", (
    tester,
  ) async {
    await pump(
      tester,
      state: const SystemTrayState(
        miniPlayer: TrayMiniPlayerPrefs(enabled: false),
      ),
    );

    final tiles = tester
        .widgetList<CheckboxListTile>(find.byType(CheckboxListTile))
        .toList();
    expect(tiles.map((t) => t.onChanged == null), [false, true, true]);
  });

  testWidgets("a mini-player option reports the preferences with it changed", (
    tester,
  ) async {
    TrayMiniPlayerPrefs? changed;
    await pump(tester, onMini: (prefs) => changed = prefs);

    await tester.tap(find.text(l.trayMiniPlayerArtwork));
    expect(changed?.artwork, isFalse);
    expect(changed?.enabled, isTrue);
  });

  testWidgets("the page opens with a header matching its spec", (
    tester,
  ) async {
    final bloc = SystemTrayBloc(SystemTrayApi(MemoryKeyValueStore()));
    addTearDown(bloc.close);
    final spec = systemTrayPageSpec(
      tray: bloc,
      onModeChanged: (_) {},
      onMiniPlayerChanged: (_) {},
    );
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: SystemTrayLocalizations.localizationsDelegates,
        home: Scaffold(
          body: Builder(
            builder: (context) => spec.builder(context, active: true),
          ),
        ),
      ),
    );

    final header = tester.widget<PreferencesPageHeader>(
      find.byType(PreferencesPageHeader),
    );
    expect(header.icon, spec.icon);
    expect(header.text, spec.title(app));
    expect(
      tester.getTopLeft(find.byType(PreferencesPageHeader)).dy,
      lessThan(tester.getTopLeft(find.byType(PreferencesGroup).first).dy),
    );
  });
}

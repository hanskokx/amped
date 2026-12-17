import "dart:io";

import "package:amped_l10n/amped_l10n.dart";
import "package:amped_preferences/amped_preferences.dart";
import "package:amped_skin/amped_skin.dart";
import "package:amped_skins/amped_skins.dart";
import "package:amped_skins/src/generated/skins_localizations.dart";
import "package:amped_skins/src/screens/skins_pages.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";

class _Skins extends ChangeNotifier implements SkinManager {
  _Skins(this.active);

  @override
  SkinInfo active;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Host extends ChangeNotifier implements SkinsPreferencesHost {
  _Host(this.skins, this.previewer);

  @override
  final SkinManager skins;

  @override
  final SkinPreviewer previewer;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  final l = lookupAppLocalizations(const Locale("en"));
  final l10n = lookupSkinsLocalizations(const Locale("en"));
  late Directory temp;

  setUp(() => temp = Directory.systemTemp.createTempSync("amped_skins_page"));
  tearDown(() => temp.deleteSync(recursive: true));

  Future<_Skins> pump(WidgetTester tester, SkinInfo active) async {
    final registry = await tester.runAsync(() => SkinRegistry.load(temp));
    final skins = _Skins(active);
    final host = _Host(
      skins,
      SkinPreviewer(registry!, SkinManager.defaultFormats),
    );
    tester.view
      ..physicalSize = const Size(900, 900)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: const [
          ...AppLocalizations.localizationsDelegates,
          SkinsLocalizations.delegate,
        ],
        home: Scaffold(body: SkinsOverviewPage(host: host)),
      ),
    );
    await tester.pump();
    return skins;
  }

  testWidgets("the page shows the skin that is on, headed Skins", (
    tester,
  ) async {
    await pump(tester, const SkinInfo(name: "Base", builtIn: true));

    expect(find.byType(PreferencesPageHeader), findsOneWidget);
    expect(find.text(l.skins), findsOneWidget);
    expect(find.text(l10n.skinsActiveSection), findsOneWidget);
    expect(find.text("Base"), findsOneWidget);
    expect(find.text(SkinFormat.classic.label(l10n)), findsOneWidget);
    expect(find.text(l10n.skinsSummaryHint), findsOneWidget);
    expect(find.byType(SkinPreview), findsOneWidget);
  });

  testWidgets("the header matches the page's spec", (tester) async {
    await pump(tester, const SkinInfo(name: "Base", builtIn: true));

    final registry = await tester.runAsync(() => SkinRegistry.load(temp));
    final spec = skinsOverviewPageSpec(
      host: _Host(
        _Skins(const SkinInfo(name: "Base")),
        SkinPreviewer(registry!, SkinManager.defaultFormats),
      ),
    );
    final header = tester.widget<PreferencesPageHeader>(
      find.byType(PreferencesPageHeader),
    );
    expect(header.icon, spec.icon);
    expect(header.text, spec.title(l));
  });

  testWidgets("a classic skin has no settings to set up", (tester) async {
    await pump(tester, const SkinInfo(name: "Base", builtIn: true));

    expect(find.text(l10n.modernSettings), findsNothing);
    expect(find.text(l10n.applyAction), findsNothing);
  });

  testWidgets("the page follows the skin when another is put on", (
    tester,
  ) async {
    final skins = await pump(tester, const SkinInfo(name: "Base"));

    skins
      ..active = const SkinInfo(name: "Other")
      ..notifyListeners();
    await tester.pump();

    expect(find.text("Other"), findsOneWidget);
    expect(find.text("Base"), findsNothing);
  });
}

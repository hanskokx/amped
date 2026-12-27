import "dart:io";

import "package:amped/src/common/amped_dialog.dart";
import "package:amped/src/dialogs/about_window.dart";
import "package:amped_l10n/amped_l10n.dart";
import "package:amped_platform_ui/amped_platform_ui.dart";
import "package:amped_shared_ui/amped_shared_ui.dart";
import "package:amped_wasabi/amped_wasabi.dart";
import "package:archive/archive.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";
import "package:package_info_plus/package_info_plus.dart";

import "../packages/core/amped_wasabi/test/wasabi_view_test.dart" show FakeHost;
import "registered_dialogs.dart";

Directory _extractAmpedModern() {
  final directory = Directory.systemTemp.createTempSync("about_window");
  final archive = ZipDecoder().decodeBytes(
    File("packages/core/amped_wasabi/assets/skins/Amped-Modern.wal")
        .readAsBytesSync(),
  );
  for (final entry in archive) {
    if (!entry.isFile) continue;
    File("${directory.path}/${entry.name}")
      ..createSync(recursive: true)
      ..writeAsBytesSync(entry.content);
  }
  return directory;
}

void main() {
  final localizations = lookupAppLocalizations(const Locale("en"));
  final notes = [
    localizations.aboutReportBugNote,
    localizations.aboutReportBugFailed,
  ];

  setUp(() {
    PackageInfo.setMockInitialValues(
      appName: "Amped",
      packageName: "amped",
      version: "0.1.1",
      buildNumber: "1",
      buildSignature: "",
    );
  });

  Future<void> pump(WidgetTester tester, Widget window) async {
    tester.view.physicalSize = specOf(AmpedDialog.about).size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        home: Scaffold(body: window),
      ),
    );
    await tester.pump(const Duration(milliseconds: 500));
  }

  testWidgets("the licenses are a button away", (tester) async {
    await pump(tester, AboutWindow(skin: null, host: FakeHost()));
    await tester.tap(find.text(localizations.aboutLicenses));
    // The list loads for as long as it likes: a few frames open the page.
    for (var frame = 0; frame < 5; frame++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
    expect(find.byType(PlatformLicensePage), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  test("the About window can't be resized", () {
    expect(specOf(AmpedDialog.about).resizable, isFalse);
  });

  for (final (index, note) in notes.indexed) {
    // An overflow fails the test by itself.
    testWidgets("it all fits under the tabs, with bug report note $index", (
      tester,
    ) async {
      final skin = (await tester.runAsync(
        () => WasabiSkinData.load(_extractAmpedModern()),
      ))!;
      await pump(
        tester,
        AboutWindow(skin: skin, host: FakeHost(), reportNote: note),
      );
      expect(find.byType(TabBar), findsOneWidget);
      expect(find.text(note), findsOneWidget);
      expect(find.byType(SingleChildScrollView), findsNothing);

      await tester.tap(find.text(localizations.skinMenu));
      await tester.pumpAndSettle(const Duration(milliseconds: 50));
      expect(
        tester.getSize(find.byType(WasabiAboutPanel)),
        WasabiAboutPanel.size,
      );
      await tester.pumpWidget(const SizedBox());
    });
  }

  testWidgets("it offers the Buy Me a Coffee button", (tester) async {
    await pump(tester, AboutWindow(skin: null, host: FakeHost()));
    expect(find.byType(BuyMeACoffeeButton), findsOneWidget);
  });

  testWidgets("the About page can leave the coffee button out", (
    tester,
  ) async {
    await pump(tester, const AboutPage(offersCoffee: false));
    expect(find.byType(BuyMeACoffeeButton), findsNothing);
  });

  testWidgets("its links are rows of one card", (tester) async {
    await pump(tester, AboutWindow(skin: null, host: FakeHost()));
    for (final label in [
      "www.amped-player.com",
      localizations.aboutReportBug,
      localizations.aboutLicenses,
    ]) {
      expect(
        find.ancestor(
          of: find.widgetWithText(PlatformListTile, label),
          matching: find.byType(PlatformCard),
        ),
        findsOneWidget,
        reason: label,
      );
    }
    expect(find.byType(PlatformCard), findsOneWidget);
  });

  testWidgets("the buttons sit at the bottom, clear of what Amped is", (
    tester,
  ) async {
    await pump(tester, AboutWindow(skin: null, host: FakeHost()));
    final window = specOf(AmpedDialog.about).size;
    final card = tester.getRect(find.byType(PlatformCard));
    final coffee = tester.getRect(find.byType(BuyMeACoffeeButton));
    final tagline = tester.getRect(find.text(localizations.ampedTagline));
    expect(window.height - card.bottom, lessThanOrEqualTo(32));
    expect(coffee.top - tagline.bottom, greaterThanOrEqualTo(32));
    expect(card.top - coffee.bottom, greaterThanOrEqualTo(28));
  });

  testWidgets("without a modern skin there are no tabs", (tester) async {
    await pump(tester, AboutWindow(skin: null, host: FakeHost()));
    expect(find.byType(TabBar), findsNothing);
  });

  testWidgets("the licenses open with no window around them", (tester) async {
    await pump(tester, const AmpedLicenses());
    for (var frame = 0; frame < 5; frame++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
    final page = tester.widget<PlatformLicensePage>(
      find.byType(PlatformLicensePage),
    );
    expect(page.applicationName, localizations.appName);
    await tester.pumpWidget(const SizedBox());
  });
}

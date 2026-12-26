import "dart:io";
import "dart:typed_data";

import "package:amped_l10n/amped_l10n.dart";
import "package:amped_preferences/amped_preferences.dart";
import "package:amped_skin/amped_skin.dart";
import "package:amped_skins/src/generated/skins_localizations.dart";
import "package:amped_skins/src/screens/skins_pages.dart";
import "package:amped_wasabi/amped_wasabi.dart";
import "package:archive/archive.dart";
import "package:flutter/gestures.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";

import "support/skins_host.dart";

Uint8List _classicZip() {
  final out = Uint8List(58);
  ByteData.sublistView(out)
    ..setUint8(0, 0x42)
    ..setUint8(1, 0x4D)
    ..setUint32(2, out.length, Endian.little)
    ..setUint32(10, 54, Endian.little)
    ..setUint32(14, 40, Endian.little)
    ..setInt32(18, 1, Endian.little)
    ..setInt32(22, 1, Endian.little)
    ..setUint16(26, 1, Endian.little)
    ..setUint16(28, 24, Endian.little);
  final archive = Archive()..addFile(ArchiveFile.bytes("Skin/Main.bmp", out));
  return ZipEncoder().encodeBytes(archive);
}

void main() {
  final l = lookupAppLocalizations(const Locale("en"));
  final l10n = lookupSkinsLocalizations(const Locale("en"));
  late Directory temp;
  late TestSkinsHost host;
  var added = 0;

  setUp(() {
    temp = Directory.systemTemp.createTempSync("amped_skins_pages");
    added = 0;
  });
  tearDown(() => temp.deleteSync(recursive: true));

  /// Lets real time pass in small steps, for the loading of a skin, which
  /// reads files and decodes pictures off the test clock, and for what a
  /// finished step sets going.
  Future<void> realDelay(WidgetTester tester, [int steps = 40]) async {
    for (var i = 0; i < steps; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 2)),
      );
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  /// Steps until [done] holds.
  Future<void> until(WidgetTester tester, bool Function() done) async {
    for (var i = 0; i < 3000 && !done(); i++) {
      await realDelay(tester, 1);
    }
    await tester.pump(const Duration(milliseconds: 400));
  }

  /// Waits for the modern skin on show to finish loading.
  Future<void> settle(WidgetTester tester) => until(
    tester,
    () => find.text(l10n.modernSettingsOptions).evaluate().isNotEmpty,
  );

  Future<void> pumpPage(
    WidgetTester tester,
    Widget Function() page, {
    bool importMine = false,
    List<String> themes = const [],
    Size size = const Size(1100, 900),
  }) async {
    await tester.runAsync(() async {
      host = await TestSkinsHost.create(temp);
      if (importMine) {
        await host.skins.importArchive(_classicZip(), fileName: "Mine.wsz");
        // Importing puts the skin on; the page starts from the modern one.
        await host.skins.apply(skinNamed(host, "Amped Modern"));
      }
      if (themes.isNotEmpty) {
        await host.skins.saveColorThemes(
          "Amped Modern",
          theme: null,
          customs: [
            for (final name in themes) WasabiGammaSet(name, custom: true),
          ],
        );
      }
    });
    tester.view
      ..physicalSize = size
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: const [
          ...AppLocalizations.localizationsDelegates,
          SkinsLocalizations.delegate,
        ],
        home: Scaffold(body: page()),
      ),
    );
    await tester.pump();
  }

  Future<void> pumpBrowser(
    WidgetTester tester, {
    bool importMine = false,
    List<String> themes = const [],
  }) => pumpPage(
    tester,
    () => SkinsBrowserPage(host: host, onAddSkin: () async => added++),
    importMine: importMine,
    themes: themes,
  );

  Future<void> openSettings(WidgetTester tester, String tab) async {
    await tester.tap(find.text(l10n.modernSettings));
    await tester.pump(const Duration(milliseconds: 400));
    await until(tester, () => find.text(tab).evaluate().isNotEmpty);
    await tester.tap(find.text(tab).hitTestable());
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
  }

  testWidgets("the specs list the pages under Skins", (tester) async {
    await tester.runAsync(() async => host = await TestSkinsHost.create(temp));
    final spec = skinsBrowserPageSpec(host: host, onAddSkin: () async {});
    expect(spec.page, skinsInstalledPreferences);
    expect(spec.title(l), l.skinsInstalled);
    expect(skinsOverviewPageSpec(host: host).page, skinsPreferences);
  });

  testWidgets("both pages offer the skin studio when there is one", (
    tester,
  ) async {
    await tester.runAsync(() async => host = await TestSkinsHost.create(temp));
    var opened = 0;
    for (final spec in [
      skinsOverviewPageSpec(host: host, onOpenStudio: () => opened++),
      skinsBrowserPageSpec(
        host: host,
        onAddSkin: () async {},
        onOpenStudio: () => opened++,
      ),
    ]) {
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          home: Scaffold(
            body: Builder(
              builder: (context) => spec.builder(context, active: true),
            ),
          ),
        ),
      );
      await tester.pump();
      // Never above the page's title, against the top edge.
      expect(
        tester.getTopLeft(find.text(l.skinStudioMenu)).dy,
        greaterThan(
          tester.getTopLeft(find.byType(PreferencesPageHeader)).dy,
        ),
      );
      await tester.tap(find.text(l.skinStudioMenu));
    }
    expect(opened, 2);
  });

  testWidgets("every skin family has a name", (tester) async {
    expect(SkinFormat.classic.label(l10n), l10n.classicSkin);
    expect(SkinFormat.wasabi.label(l10n), l10n.modernSkin);
    expect(SkinFormat.bamp.label(l10n), l10n.bampSkin);
    expect(SkinFormat.audacious.label(l10n), l10n.audaciousSkin);
  });

  testWidgets("the list marks the skin that is on; Apply waits for a pick", (
    tester,
  ) async {
    await pumpBrowser(tester, importMine: true);

    expect(find.text("Amped Classic"), findsOneWidget);
    expect(find.text("Mine"), findsOneWidget);
    expect(find.byIcon(Icons.check), findsOneWidget);

    OutlinedButton apply() => tester.widget<OutlinedButton>(
      find.widgetWithText(OutlinedButton, l10n.applyAction),
    );
    expect(apply().onPressed, isNull);

    await tester.tap(find.text("Mine"));
    await tester.pump();
    expect(apply().onPressed, isNotNull);

    // Skin Settings is for modern skins: a classic pick keeps the page on
    // the list.
    await tester.tap(find.text(l10n.modernSettings));
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text(l10n.skinImport), findsOneWidget);
  });

  testWidgets("Apply puts the picked skin on; OK does and closes", (
    tester,
  ) async {
    await pumpBrowser(tester, importMine: true);

    await tester.tap(find.text("Mine"));
    await tester.pump();
    await tester.tap(find.widgetWithText(OutlinedButton, l10n.applyAction));
    await until(tester, () => host.skins.active.name == "Mine");
    expect(host.skins.active.name, "Mine");
    expect(host.closed, 0);

    await tester.tap(find.text("Amped Classic"));
    await tester.pump();
    await tester.tap(find.widgetWithText(FilledButton, l.ok));
    await until(tester, () => host.skins.active.name == "Amped Classic");
    expect(host.skins.active.name, "Amped Classic");
    expect(host.closed, 1);
  });

  testWidgets("Apply says which skin could not load", (tester) async {
    await pumpBrowser(tester, importMine: true);
    final mine = skinNamed(host, "Mine");
    mine.directory!.deleteSync(recursive: true);
    await tester.tap(find.text("Mine"));
    await tester.pump();
    await tester.tap(find.widgetWithText(OutlinedButton, l10n.applyAction));
    await until(
      tester,
      () => find.text(l.skinLoadFailed("Mine")).evaluate().isNotEmpty,
    );

    expect(find.text(l.skinLoadFailed("Mine")), findsOneWidget);
    expect(host.skins.active.name, "Amped Modern");
    await tester.tap(find.text(l.ok).last);
    await tester.pumpAndSettle();
    expect(find.text(l.skinLoadFailed("Mine")), findsNothing);
  });

  testWidgets("Cancel closes and leaves the skin as it was", (tester) async {
    await pumpBrowser(tester, importMine: true);
    await tester.tap(find.text("Mine"));
    await tester.pump();
    await tester.tap(find.widgetWithText(OutlinedButton, l.cancel));
    await tester.pump();
    expect(host.closed, 1);
    expect(host.skins.active.name, "Amped Modern");
  });

  testWidgets("the drop target asks to add skins", (tester) async {
    await pumpBrowser(tester);
    await tester.tap(find.text(l10n.skinImport));
    await tester.pump();
    expect(added, 1);
  });

  testWidgets("removing a skin asks first, and can be called off", (
    tester,
  ) async {
    await pumpBrowser(tester, importMine: true);

    // The bundled skins cannot be removed: only Mine has a delete button.
    expect(find.byIcon(Icons.delete_outline), findsOneWidget);
    await tester.tap(find.byIcon(Icons.delete_outline));
    await tester.pump();
    expect(find.text(l.removeAction), findsOneWidget);

    await tester.tap(find.widgetWithText(TextButton, l.cancel));
    await tester.pump();
    expect(find.text(l.removeAction), findsNothing);
    expect(find.text("Mine"), findsOneWidget);

    await tester.tap(find.byIcon(Icons.delete_outline));
    await tester.pump();
    await tester.tap(find.text(l.removeAction));
    await until(tester, () => host.skins.skins.every((s) => s.name != "Mine"));
    expect(find.text("Mine"), findsNothing);
    expect(host.skins.skins.any((s) => s.name == "Mine"), isFalse);
  });

  testWidgets("a modern skin's options can be set and applied", (
    tester,
  ) async {
    await pumpBrowser(tester);
    await openSettings(tester, l10n.modernSettingsOptions);

    final boxes = find.byType(CheckboxListTile);
    expect(boxes, findsWidgets);
    final before = tester.widget<CheckboxListTile>(boxes.first).value;
    await tester.tap(boxes.first);
    await tester.pump();
    expect(tester.widget<CheckboxListTile>(boxes.first).value, before != true);

    // A change makes Apply available for the skin that is on.
    final apply = find.widgetWithText(OutlinedButton, l10n.applyAction);
    expect(tester.widget<OutlinedButton>(apply).onPressed, isNotNull);
    await tester.tap(apply);
    await realDelay(tester);
    expect(tester.widget<OutlinedButton>(apply).onPressed, isNull);
  });

  testWidgets("color themes are listed, picked, cloned, edited and deleted", (
    tester,
  ) async {
    await pumpBrowser(tester);
    await openSettings(tester, l10n.modernSettingsColorThemes);

    expect(find.byType(ColorThemeTile), findsWidgets);
    expect(find.text("Amethyst"), findsOneWidget);
    // The skin's own themes cannot be edited.
    expect(find.byType(ThemeEditor), findsNothing);

    // Hovering a theme offers to clone it; the clone is the user's own, and
    // is put on, with an editor.
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: Offset.zero);
    addTearDown(mouse.removePointer);
    await mouse.moveTo(tester.getCenter(find.text("Amethyst")));
    await tester.pump();
    expect(find.byTooltip(l.delete), findsNothing);
    await tester.tap(find.byTooltip(l10n.colorThemeClone));
    await tester.pump();
    expect(find.byType(ThemeNameDialog), findsOneWidget);
    expect(
      find.widgetWithText(TextField, "Amethyst (${l10n.colorThemeCustom})"),
      findsOneWidget,
    );
    await tester.enterText(find.byType(TextField), "Dawn");
    await tester.tap(
      find.descendant(
        of: find.byType(ThemeNameDialog),
        matching: find.widgetWithText(FilledButton, l.ok),
      ),
    );
    await tester.pump(const Duration(milliseconds: 400));
    await tester.scrollUntilVisible(
      find.text("Dawn"),
      300,
      scrollable: find
          .descendant(
            of: find.byType(ColorThemesTab),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    expect(find.text("Dawn"), findsOneWidget);
    expect(find.byType(ThemeEditor), findsOneWidget);

    await tester.drag(find.byType(Slider).first, const Offset(60, 0));
    await tester.pump();
    await tester.tap(find.text(l10n.colorThemeBoost));
    await tester.pump();
    await tester.tap(find.byType(DropdownButton<int>));
    await tester.pump();
    await tester.tap(find.text(l10n.colorThemeGrayAverage).last);
    await tester.pump();

    // Another theme can be picked, which leaves the editor.
    await tester.scrollUntilVisible(
      find.text("Amethyst"),
      -300,
      scrollable: find
          .descendant(
            of: find.byType(ColorThemesTab),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await tester.tap(find.text("Amethyst"));
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byType(ThemeEditor), findsNothing);

    // Delete the clone again.
    await tester.scrollUntilVisible(
      find.text("Dawn"),
      300,
      scrollable: find
          .descendant(
            of: find.byType(ColorThemesTab),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await mouse.moveTo(tester.getCenter(find.text("Dawn")));
    await tester.pump();
    await tester.tap(find.byTooltip(l.delete));
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text("Dawn"), findsNothing);
  });

  testWidgets("a clone can be called off, and a taken name gets a number", (
    tester,
  ) async {
    await pumpBrowser(tester);
    await openSettings(tester, l10n.modernSettingsColorThemes);

    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: Offset.zero);
    addTearDown(mouse.removePointer);
    await mouse.moveTo(tester.getCenter(find.text("Amethyst")));
    await tester.pump();
    await tester.tap(find.byTooltip(l10n.colorThemeClone));
    await tester.pump();
    await tester.tap(find.widgetWithText(TextButton, l.cancel));
    await tester.pump();
    expect(find.byType(ThemeNameDialog), findsNothing);

    await mouse.moveTo(tester.getCenter(find.text("Amethyst")));
    await tester.pump();
    await tester.tap(find.byTooltip(l10n.colorThemeClone));
    await tester.pump();
    await tester.enterText(find.byType(TextField), "Amethyst");
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text("Amethyst 2"), findsOneWidget);
  });

  testWidgets("the overview shows the modern skin that is on, with options", (
    tester,
  ) async {
    await pumpPage(
      tester,
      () => SkinsOverviewPage(host: host),
      size: const Size(1100, 1400),
    );
    await settle(tester);

    expect(find.text(l10n.modernSettings), findsOneWidget);
    expect(find.text(l10n.modernSettingsOptions), findsOneWidget);
    FilledButton apply() => tester.widget<FilledButton>(
      find.widgetWithText(FilledButton, l10n.applyAction),
    );
    await tester.tap(find.byType(CheckboxListTile).first);
    await tester.pump();
    expect(apply().onPressed, isNotNull);
    await tester.ensureVisible(
      find.widgetWithText(FilledButton, l10n.applyAction),
    );
    await tester.pump();
    await tester.tap(find.widgetWithText(FilledButton, l10n.applyAction));
    await until(tester, () => apply().onPressed == null);
    expect(apply().onPressed, isNull);

    await tester.ensureVisible(find.text(l10n.modernSettingsColorThemes));
    await tester.pump();
    await tester.tap(find.text(l10n.modernSettingsColorThemes));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byType(ColorThemeTile), findsWidgets);
  });

  testWidgets("a narrow overview stacks the preview over the details", (
    tester,
  ) async {
    await pumpPage(
      tester,
      () => SkinsOverviewPage(host: host),
      size: const Size(500, 1400),
    );
    await settle(tester);
    expect(find.text("Amped Modern"), findsWidgets);
    expect(find.text(SkinFormat.wasabi.label(l10n)), findsWidgets);
  });

  testWidgets("the overview of a classic skin has no settings", (
    tester,
  ) async {
    await pumpPage(tester, () => SkinsOverviewPage(host: host));
    await tester.runAsync(
      () => host.skins.apply(skinNamed(host, "Amped Classic")),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text(l10n.modernSettings), findsNothing);
    expect(find.text("Amped Classic"), findsWidgets);
  });

  testWidgets("comments fold away under the heading", (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        localizationsDelegates: [
          ...AppLocalizations.localizationsDelegates,
          SkinsLocalizations.delegate,
        ],
        home: Scaffold(body: SkinComments(comment: " Made with care ")),
      ),
    );
    expect(find.text("Made with care"), findsOneWidget);
    await tester.tap(find.text(l10n.skinComments));
    await tester.pump();
    expect(find.text("Made with care"), findsNothing);
    await tester.tap(find.text(l10n.skinComments));
    await tester.pump();
    expect(find.text("Made with care"), findsOneWidget);
  });

  testWidgets("no comments show nothing", (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        localizationsDelegates: [
          ...AppLocalizations.localizationsDelegates,
          SkinsLocalizations.delegate,
        ],
        home: Scaffold(body: SkinComments(comment: "  ")),
      ),
    );
    expect(find.text(l10n.skinComments), findsNothing);
  });
}

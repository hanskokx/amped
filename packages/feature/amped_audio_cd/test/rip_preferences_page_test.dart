import "dart:io";

import "package:amped_audio_cd/amped_audio_cd.dart";
import "package:amped_l10n/amped_l10n.dart";
import "package:amped_preferences/amped_preferences.dart";
import "package:amped_storage/amped_storage.dart";
import "package:flutter/services.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";

final _hasArial = File(
  "/System/Library/Fonts/Supplemental/Arial.ttf",
).existsSync();

void main() {
  final l10n = lookupAudioCdLocalizations(const Locale("en"));

  // The test font is a row of squares as wide as they are tall, which no
  // real text is, so the layout is judged with a real font.
  Future<void> loadFont(WidgetTester tester) => tester.runAsync(() async {
    final file = File("/System/Library/Fonts/Supplemental/Arial.ttf");
    if (!file.existsSync()) return;
    final font = FontLoader("Arial")
      ..addFont(Future.value(ByteData.sublistView(file.readAsBytesSync())));
    await font.load();
  });

  Future<RipSettings> pump(WidgetTester tester) async {
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = const Size(800, 2400);
    addTearDown(tester.view.reset);
    final settings = RipSettings(MemoryKeyValueStore());
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AudioCdLocalizations.localizationsDelegates,
        theme: ThemeData(fontFamily: "Arial"),
        home: Scaffold(
          body: ListenableBuilder(
            listenable: settings,
            builder: (context, _) => ListView(
              children: [
                for (final group in ripPreferences(
                  settings: settings,
                  l10n: l10n,
                  chooseFolder: () async => "/music",
                ))
                  PreferencesGroupView(group: group),
              ],
            ),
          ),
        ),
      ),
    );
    return settings;
  }

  testWidgets("a variable bitrate offers its qualities on a slider", (
    tester,
  ) async {
    final settings = await pump(tester);
    expect(find.byType(Slider), findsOneWidget);
    expect(find.text(l10n.ripVbrBestDetail), findsOneWidget);
    expect(find.text("320"), findsNothing);
    await tester.tap(find.text(l10n.ripVbrSmall));
    await tester.pumpAndSettle();
    expect(settings.vbrQuality, 6);
    await tester.tap(find.text(l10n.ripVbrBest));
    await tester.pumpAndSettle();
    expect(settings.vbrQuality, 0);
  });

  testWidgets("the pill switches to constant bitrates, kept apart", (
    tester,
  ) async {
    final settings = await pump(tester);
    await tester.tap(find.text(l10n.ripModeConstant));
    await tester.pumpAndSettle();
    expect(settings.vbr, isFalse);
    expect(find.text("320"), findsOneWidget);
    await tester.tap(find.text("320"));
    await tester.pumpAndSettle();
    expect(settings.bitrate, 320);
    expect(settings.vbrQuality, 2, reason: "the other mode keeps its own");
  });

  testWidgets("dragging the slider picks a stop", (tester) async {
    final settings = await pump(tester);
    await tester.drag(find.byType(Slider), const Offset(-2000, 0));
    await tester.pumpAndSettle();
    expect(settings.vbrQuality, 6);
  });

  testWidgets("a lossless format has no quality to choose", (tester) async {
    final settings = await pump(tester);
    expect(settings.format, RipFormat.mp3);
    expect(find.text(l10n.ripQualityLabel), findsOneWidget);
    await tester.tap(find.text(l10n.ripFormatFlac));
    await tester.pumpAndSettle();
    expect(settings.format, RipFormat.flac);
    expect(find.text(l10n.ripQualityLabel), findsNothing);
    expect(find.text(l10n.ripFormatFlacHint), findsOneWidget);
    await tester.tap(find.text(l10n.ripFormatMp3));
    await tester.pumpAndSettle();
    expect(find.text(l10n.ripQualityLabel), findsOneWidget);
  });

  testWidgets("adding to the library is a switch, on to begin with", (
    tester,
  ) async {
    final settings = await pump(tester);
    expect(settings.addToLibrary, isTrue);
    await tester.tap(find.text(l10n.ripAddToLibrary));
    await tester.pump();
    expect(settings.addToLibrary, isFalse);
  });

  testWidgets("on a narrow screen no label overflows", skip: !_hasArial, (
    tester,
  ) async {
    await loadFont(tester);
    final settings = await pump(tester);
    await settings.setVbr(false);
    tester.view.physicalSize = const Size(320, 2400);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets("the cover can be left out of the files", (tester) async {
    final settings = await pump(tester);
    await tester.tap(find.text(l10n.ripEmbedCover));
    await tester.pump();
    expect(settings.embedCover, isFalse);
  });

  testWidgets("a default folder can be chosen and cleared", (tester) async {
    final settings = await pump(tester);
    expect(find.text(l10n.ripDefaultFolderClear), findsNothing);
    await tester.tap(find.text(l10n.ripDefaultFolder));
    await tester.pumpAndSettle();
    expect(settings.folder, "/music");
    expect(find.text("/music"), findsOneWidget);
    await tester.tap(find.text(l10n.ripDefaultFolderClear));
    await tester.pumpAndSettle();
    expect(settings.folder, isNull);
  });

  testWidgets("the file names are typed over the default", (tester) async {
    final settings = await pump(tester);
    final field = find.byType(TextField);
    expect(
      tester.widget<TextField>(field).decoration!.hintText,
      RipSettings.defaultTemplate,
    );
    expect(
      tester.widget<TextField>(field).controller!.text,
      RipSettings.defaultTemplate,
    );
    await tester.enterText(field, "{album}/{title}.{type}");
    await tester.pumpAndSettle();
    expect(settings.template, "{album}/{title}.{type}");
    expect(
      find.textContaining("Kind of Blue/So What.mp3"),
      findsOneWidget,
    );
  });

  testWidgets("each token is listed beside what it stands for", (tester) async {
    await pump(tester);
    final legend = find.byType(PreferenceLegend);
    Offset at(String text) => tester.getTopLeft(
      find.descendant(of: legend, matching: find.text(text)),
    );

    // A meaning that wraps is taller than its token, so their middles line up.
    double middle(String text) => tester
        .getCenter(find.descendant(of: legend, matching: find.text(text)))
        .dy;
    expect(middle(l10n.ripTokenArtist), middle("{artist}"));
    expect(middle(l10n.ripTokenQuality), middle("{quality}"));
    // Tokens and meanings each start in line down their column.
    expect(at("{year}").dx, at("{artist}").dx);
    expect(at(l10n.ripTokenYear).dx, at(l10n.ripTokenArtist).dx);
    expect(at(l10n.ripTokenTrack).dx, at(l10n.ripTokenAlbum).dx);
  });

  testWidgets("the page is Optical Discs, with ripping one section of it", (
    tester,
  ) async {
    final app = lookupAppLocalizations(const Locale("en"));
    final spec = opticalDiscsPageSpec(
      settings: RipSettings(MemoryKeyValueStore()),
      chooseFolder: () async => null,
    );
    expect(spec.page.name, "opticalDiscs");
    expect(spec.title(app), "Optical Discs");
    final groups = ripPreferences(
      settings: RipSettings(MemoryKeyValueStore()),
      l10n: l10n,
      chooseFolder: () async => null,
    );
    expect(groups.map((group) => group.title), ["Disc ripping"]);
  });
}

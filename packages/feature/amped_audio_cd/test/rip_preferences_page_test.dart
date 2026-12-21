import "dart:io";

import "package:amped_audio_cd/amped_audio_cd.dart";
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

  testWidgets("adding to the library is a switch, off to begin with", (
    tester,
  ) async {
    final settings = await pump(tester);
    expect(settings.addToLibrary, isFalse);
    await tester.tap(find.text(l10n.ripAddToLibrary));
    await tester.pump();
    expect(settings.addToLibrary, isTrue);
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
}

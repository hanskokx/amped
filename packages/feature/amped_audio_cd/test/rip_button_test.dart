import "package:amped_audio_cd/amped_audio_cd.dart";
import "package:amped_storage/amped_storage.dart";
import "package:flutter/services.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";

void main() {
  late RipSettings settings;
  late List<RipOptions> ripped;

  setUp(() {
    settings = RipSettings(MemoryKeyValueStore());
    ripped = [];
  });

  Future<void> show(WidgetTester tester) async {
    // The menu is tall.
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = const Size(800, 1600);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AudioCdLocalizations.localizationsDelegates,
        home: Scaffold(
          body: Center(
            child: RipButton(settings: settings, onRip: ripped.add),
          ),
        ),
      ),
    );
  }

  Future<void> openOptions(WidgetTester tester) async {
    await tester.tap(find.byIcon(Icons.arrow_drop_down));
    await tester.pumpAndSettle();
  }

  Future<void> closeOptions(WidgetTester tester) async {
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
  }

  testWidgets("the button rips with the preferences as they are", (
    tester,
  ) async {
    await show(tester);
    await tester.tap(find.text("Rip Disc"));

    expect(ripped.single.format, RipFormat.mp3);
    expect(ripped.single.vbr, isTrue);
    expect(ripped.single.embedCover, isTrue);
  });

  testWidgets("the options change one rip, not the preferences", (
    tester,
  ) async {
    await show(tester);
    await openOptions(tester);
    await tester.tap(find.text("FLAC"));
    await tester.pumpAndSettle();
    await closeOptions(tester);
    await tester.tap(find.text("Rip Disc"));
    await tester.pumpAndSettle();

    expect(ripped.single.format, RipFormat.flac);
    expect(settings.format, RipFormat.mp3);

    // The change lasted for that rip only.
    await tester.tap(find.text("Rip Disc"));
    expect(ripped.last.format, RipFormat.mp3);
  });

  testWidgets("a lossless format has no quality to choose", (tester) async {
    await show(tester);
    await openOptions(tester);
    final l10n = lookupAudioCdLocalizations(const Locale("en"));
    expect(find.text(l10n.ripQualityLabel), findsOneWidget);

    await tester.tap(find.text("WAV"));
    await tester.pumpAndSettle();
    expect(find.text(l10n.ripQualityLabel), findsNothing);
  });

  testWidgets(
    "constant bitrate lists bitrates, and the cover and library can be switched",
    (
      tester,
    ) async {
      await show(tester);
      await openOptions(tester);
      final l10n = lookupAudioCdLocalizations(const Locale("en"));
      await tester.tap(find.text(l10n.ripModeConstant));
      await tester.pumpAndSettle();
      expect(find.text(l10n.ripBitrate(320)), findsOneWidget);
      await tester.tap(find.text(l10n.ripBitrate(320)));
      await tester.pumpAndSettle();
      await tester.tap(find.text(l10n.ripEmbedCover));
      await tester.pumpAndSettle();
      await tester.tap(find.text(l10n.ripAddToLibrary));
      await tester.pumpAndSettle();
      await closeOptions(tester);
      await tester.tap(find.text("Rip Disc"));

      expect(ripped.single.vbr, isFalse);
      expect(ripped.single.bitrate, 320);
      expect(ripped.single.embedCover, isFalse);
      expect(ripped.single.addToLibrary, isNot(settings.options.addToLibrary));
    },
  );

  testWidgets("a change of the preferences replaces the changes of the rip", (
    tester,
  ) async {
    await show(tester);
    await openOptions(tester);
    await tester.tap(find.text("FLAC"));
    await tester.pumpAndSettle();
    await settings.setFormat(RipFormat.wav);
    await tester.pumpAndSettle();
    await closeOptions(tester);
    await tester.tap(find.text("Rip Disc"));

    expect(ripped.single.format, RipFormat.wav);
  });

  testWidgets("a new settings object starts the options over", (tester) async {
    await show(tester);
    await openOptions(tester);
    await tester.tap(find.text("FLAC"));
    await tester.pumpAndSettle();
    final other = RipSettings(MemoryKeyValueStore());
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AudioCdLocalizations.localizationsDelegates,
        home: Scaffold(
          body: Center(
            child: RipButton(settings: other, onRip: ripped.add),
          ),
        ),
      ),
    );
    await closeOptions(tester);
    await tester.tap(find.text("Rip Disc"));

    expect(ripped.single.format, RipFormat.mp3);
  });
}

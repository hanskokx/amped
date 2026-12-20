import "package:amped_audio_cd/amped_audio_cd.dart";
import "package:amped_preferences/amped_preferences.dart";
import "package:amped_storage/amped_storage.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";

void main() {
  final l10n = lookupAudioCdLocalizations(const Locale("en"));

  Future<RipSettings> pump(WidgetTester tester) async {
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = const Size(800, 2400);
    addTearDown(tester.view.reset);
    final settings = RipSettings(MemoryKeyValueStore());
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AudioCdLocalizations.localizationsDelegates,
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

  testWidgets("a variable bitrate offers its qualities, not bitrates", (
    tester,
  ) async {
    await pump(tester);
    expect(find.text(l10n.ripVbr2), findsOneWidget);
    expect(find.text(l10n.ripBitrate(320)), findsNothing);
  });

  testWidgets("choosing a constant bitrate shows the bitrates", (tester) async {
    final settings = await pump(tester);
    await tester.tap(find.text(l10n.ripModeConstant));
    await tester.pump();
    expect(settings.vbr, isFalse);
    expect(find.text(l10n.ripBitrate(320)), findsOneWidget);
    await tester.tap(find.text(l10n.ripBitrate(320)));
    await tester.pump();
    expect(settings.bitrate, 320);
  });

  testWidgets("the cover can be left out of the files", (tester) async {
    final settings = await pump(tester);
    await tester.tap(find.text(l10n.ripEmbedCover));
    await tester.pump();
    expect(settings.embedCover, isFalse);
  });
}

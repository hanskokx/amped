import "package:amped/src/app/shared_localizations.dart";
import "package:amped/src/mobile/source_choice_dialog.dart";
import "package:amped_l10n/amped_l10n.dart";
import "package:amped_library/amped_library.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";

SourcedTrack _copy(
  String id,
  String label,
  RemoteSourceType? type, {
  int? bitrate,
  int? sampleRate,
  int? channels,
}) => SourcedTrack(
  sourceId: id,
  label: label,
  type: type,
  tags: TrackTags(
    "$id/1",
    title: "Song",
    artist: "Band",
    album: "Record",
    bitrate: bitrate,
    sampleRate: sampleRate,
    channels: channels,
  ),
);

void main() {
  Future<ChosenSource?> open(
    WidgetTester tester,
    SourcePromptRequest request,
  ) async {
    ChosenSource? chosen;
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: sharedLocalizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () async => chosen = await showSourceChoice(
              context,
              request,
            ),
            child: const Text("open"),
          ),
        ),
      ),
    );
    await tester.tap(find.text("open"));
    await tester.pumpAndSettle();
    return chosen;
  }

  final request = SourcePromptRequest(
    remaining: 2,
    item: CombinedItem([
      _copy("a", "Home", RemoteSourceType.navidrome, bitrate: 128),
      _copy(
        "b",
        "Away",
        RemoteSourceType.plex,
        bitrate: 1000,
        sampleRate: 44100,
        channels: 2,
      ),
      _copy("l", "Local", null),
    ]),
  );

  testWidgets("each copy shows its source and what it says of its sound", (
    tester,
  ) async {
    await open(tester, request);
    expect(find.text("Song"), findsOneWidget);
    expect(find.text("Band · Record"), findsOneWidget);
    expect(find.text("Navidrome / Subsonic"), findsOneWidget);
    expect(find.text("Plex"), findsOneWidget);
    expect(find.text("128 kbps"), findsOneWidget);
    expect(find.text("1000 kbps · 44.1 kHz · Stereo"), findsOneWidget);
    expect(find.text("This device"), findsOneWidget);
    expect(find.text("No quality details"), findsOneWidget);
  });

  testWidgets("only the better copy is badged", (tester) async {
    await open(tester, request);
    expect(find.text("Best quality"), findsOneWidget);
  });

  testWidgets("a tap chooses the copy, and the switch remembers it", (
    tester,
  ) async {
    ChosenSource? chosen;
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: sharedLocalizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () async =>
                chosen = await showSourceChoice(context, request),
            child: const Text("open"),
          ),
        ),
      ),
    );
    await tester.tap(find.text("open"));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(Switch));
    await tester.tap(find.byKey(const ValueKey("choice:b")));
    await tester.pumpAndSettle();
    expect(chosen?.sourceId, "b");
    expect(chosen?.remember, isTrue);
  });
}

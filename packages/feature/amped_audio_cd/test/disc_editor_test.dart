import "package:amped_audio_cd/amped_audio_cd.dart";
import "package:amped_storage/amped_storage.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";

import "fakes.dart";

AudioDisc _disc() => AudioDisc(
  disc: disc(),
  sourceId: "disc-1",
  metadata: DiscLookupApi.parseDiscId(
    discAnswer(twoTrackToc().musicBrainzDiscId),
    twoTrackToc().musicBrainzDiscId,
  )!,
);

Widget _host(Widget child) => MaterialApp(
  localizationsDelegates: AudioCdLocalizations.localizationsDelegates,
  home: Scaffold(body: SizedBox(width: 640, height: 560, child: child)),
);

void main() {
  final l10n = lookupAudioCdLocalizations(const Locale("en"));

  group("the editor", () {
    testWidgets("a disc is edited whole: album, artist, year, every track", (
      tester,
    ) async {
      tester.view
        ..devicePixelRatio = 1
        ..physicalSize = const Size(640, 560);
      addTearDown(tester.view.reset);
      DiscEdits? saved;
      await tester.pumpWidget(
        _host(
          DiscEditFlow(disc: _disc(), onSave: (e) => saved = e, onClose: () {}),
        ),
      );
      expect(find.text("Kind of Blue"), findsOneWidget);
      expect(find.text("So What"), findsOneWidget);
      expect(find.text("Freddie Freeloader"), findsOneWidget);
      expect(find.text("1959"), findsOneWidget);

      await tester.enterText(
        find.widgetWithText(TextField, "Kind of Blue"),
        "KoB",
      );
      await tester.enterText(
        find.widgetWithText(TextField, "So What"),
        "So What?",
      );
      await tester.tap(find.text(l10n.editSave));
      await tester.pump();

      expect(saved!.album, "KoB");
      expect(saved!.tracks[1]!.title, "So What?");
      expect(saved!.artist, isNull, reason: "left alone, so not an edit");
      expect(saved!.year, isNull);
      expect(saved!.tracks[2]!.isEmpty, isTrue);
    });

    testWidgets("some tracks are edited alone, with no album fields", (
      tester,
    ) async {
      DiscEdits? saved;
      await tester.pumpWidget(
        _host(
          DiscEditFlow(
            disc: _disc(),
            tracks: const {2},
            onSave: (e) => saved = e,
            onClose: () {},
          ),
        ),
      );
      expect(find.text(l10n.editAlbum), findsNothing);
      expect(find.text("So What"), findsNothing);
      await tester.enterText(
        find.widgetWithText(TextField, "Freddie Freeloader"),
        "Freddie",
      );
      await tester.tap(find.text(l10n.editSave));
      await tester.pump();
      expect(saved!.tracks.keys, [2]);
      expect(saved!.tracks[2]!.title, "Freddie");
      expect(saved!.album, isNull);
    });

    testWidgets("cancel keeps nothing", (tester) async {
      var saved = false;
      var closed = false;
      await tester.pumpWidget(
        _host(
          DiscEditFlow(
            disc: _disc(),
            onSave: (_) => saved = true,
            onClose: () => closed = true,
          ),
        ),
      );
      await tester.tap(find.text(l10n.editCancel));
      expect(closed, isTrue);
      expect(saved, isFalse);
    });
  });

  group("the Rip Disc button", () {
    late RipSettings settings;
    setUp(() => settings = RipSettings(MemoryKeyValueStore()));

    Future<void> pump(WidgetTester tester, void Function(RipOptions) onRip) =>
        tester.pumpWidget(
          MaterialApp(
            localizationsDelegates: AudioCdLocalizations.localizationsDelegates,
            home: Scaffold(
              body: Align(
                alignment: Alignment.topLeft,
                child: RipButton(settings: settings, onRip: onRip),
              ),
            ),
          ),
        );

    testWidgets("rips with the preferences as they are", (tester) async {
      await settings.setBitrate(256);
      await settings.setVbr(false);
      RipOptions? got;
      await pump(tester, (o) => got = o);
      await tester.tap(find.text(l10n.ripButton));
      expect(got, settings.options);
      expect(got!.bitrate, 256);
    });

    testWidgets("options changed in the drop-down hold for one rip only", (
      tester,
    ) async {
      tester.view
        ..devicePixelRatio = 1
        ..physicalSize = const Size(800, 1200);
      addTearDown(tester.view.reset);
      final got = <RipOptions>[];
      await pump(tester, got.add);
      await tester.tap(find.byTooltip(l10n.ripButtonOptions));
      await tester.pumpAndSettle();
      await tester.tap(find.text(l10n.ripModeConstant));
      await tester.pumpAndSettle();
      await tester.tap(find.text(l10n.ripBitrate(320)));
      await tester.pumpAndSettle();
      await tester.tap(find.text(l10n.ripAddToLibrary));
      await tester.pumpAndSettle();
      // Close the menu and rip.
      await tester.tapAt(const Offset(10, 1150));
      await tester.pumpAndSettle();
      await tester.tap(find.text(l10n.ripButton));
      await tester.pump();

      expect(got.single.vbr, isFalse);
      expect(got.single.bitrate, 320);
      expect(got.single.addToLibrary, isTrue);
      expect(settings.vbr, isTrue, reason: "the preferences are untouched");
      expect(settings.addToLibrary, isFalse);

      await tester.tap(find.text(l10n.ripButton));
      await tester.pump();
      expect(got.last, settings.options, reason: "the next rip is as usual");
    });

    testWidgets("a lossless format hides the bitrate", (tester) async {
      tester.view
        ..devicePixelRatio = 1
        ..physicalSize = const Size(800, 1200);
      addTearDown(tester.view.reset);
      final got = <RipOptions>[];
      await pump(tester, got.add);
      await tester.tap(find.byTooltip(l10n.ripButtonOptions));
      await tester.pumpAndSettle();
      expect(find.text(l10n.ripModeVariable), findsOneWidget);
      await tester.tap(find.text(l10n.ripFormatFlac));
      await tester.pumpAndSettle();
      expect(find.text(l10n.ripModeVariable), findsNothing);
      await tester.tapAt(const Offset(10, 1150));
      await tester.pumpAndSettle();
      await tester.tap(find.text(l10n.ripButton));
      await tester.pump();
      expect(got.single.format, RipFormat.flac);
      expect(settings.format, RipFormat.mp3);
    });

    testWidgets("a change in the preferences drops the one-off options", (
      tester,
    ) async {
      tester.view
        ..devicePixelRatio = 1
        ..physicalSize = const Size(800, 1200);
      addTearDown(tester.view.reset);
      final got = <RipOptions>[];
      await pump(tester, got.add);
      await tester.tap(find.byTooltip(l10n.ripButtonOptions));
      await tester.pumpAndSettle();
      await tester.tap(find.text(l10n.ripModeConstant));
      await tester.pumpAndSettle();
      await tester.tapAt(const Offset(10, 1150));
      await tester.pumpAndSettle();
      await settings.setEmbedCover(false);
      await tester.pump();
      await tester.tap(find.text(l10n.ripButton));
      await tester.pump();
      expect(got.single, settings.options);
    });
  });
}

import "dart:typed_data";
import "dart:ui" as ui;

import "package:amped_l10n/amped_l10n.dart";
import "package:amped_storage/amped_storage.dart";
import "package:amped_system_tray/amped_system_tray.dart";
import "package:amped_system_tray/src/generated/system_tray_localizations.dart";
import "package:amped_system_tray/src/screens/system_tray_page.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";

Future<Uint8List> _png() async {
  final recorder = ui.PictureRecorder();
  ui.Canvas(recorder).drawRect(
    const ui.Rect.fromLTWH(0, 0, 4, 4),
    ui.Paint()..color = const ui.Color(0xFFFF0000),
  );
  final image = await recorder.endRecording().toImage(4, 4);
  final data = await image.toByteData(format: ui.ImageByteFormat.png);
  return data!.buffer.asUint8List();
}

void main() {
  final l = lookupSystemTrayLocalizations(const Locale("en"));
  final app = lookupAppLocalizations(const Locale("en"));

  testWidgets("the page lists its groups and warns when the tray is missing", (
    tester,
  ) async {
    final bloc = SystemTrayBloc(
      SystemTrayApi(MemoryKeyValueStore()),
      initial: const SystemTrayState(missing: true),
    );
    addTearDown(bloc.close);
    TrayMode? mode;
    TrayMiniPlayerPrefs? prefs;
    final spec = systemTrayPageSpec(
      tray: bloc,
      onModeChanged: (value) => mode = value,
      onMiniPlayerChanged: (value) => prefs = value,
    );
    await tester.binding.setSurfaceSize(const Size(800, 1600));
    addTearDown(() => tester.binding.setSurfaceSize(null));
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
    expect(spec.title(app), l.systemTrayPreferences);
    expect(find.text(l.trayMissing), findsOneWidget);
    await tester.tap(find.text(l.trayModeOffHint));
    expect(mode, TrayMode.off);
    await tester.tap(find.text(l.trayMiniPlayerShow));
    expect(prefs?.enabled, isFalse);
  });

  testWidgets("without a missing tray there is no warning", (tester) async {
    final bloc = SystemTrayBloc(SystemTrayApi(MemoryKeyValueStore()));
    addTearDown(bloc.close);
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: SystemTrayLocalizations.localizationsDelegates,
        home: Scaffold(
          body: SystemTrayPage(
            tray: bloc,
            onModeChanged: (_) {},
            onMiniPlayerChanged: (_) {},
          ),
        ),
      ),
    );
    expect(find.text(l.trayMissing), findsNothing);
  });

  group("TrayArtwork", () {
    test("loads, scales and reports a cover once", () async {
      final bytes = await _png();
      var changed = 0;
      final reads = <String>[];
      final artwork = TrayArtwork(
        read: (location) async {
          reads.add(location);
          return bytes;
        },
        changed: () => changed++,
      );
      expect(artwork.of(null), isNull);
      expect(artwork.of("a.mp3"), isNull);
      await Future<void>.delayed(const Duration(milliseconds: 200));
      expect(changed, 1);
      expect(artwork.of("a.mp3"), isNotNull);
      expect(reads, ["a.mp3"]);
    });

    test("a cover that is gone, wrong or too late is dropped", () async {
      var changed = 0;
      final artwork = TrayArtwork(
        read: (location) async => switch (location) {
          "none" => null,
          "bad" => Uint8List.fromList([1, 2, 3]),
          "throws" => throw StateError("no"),
          _ => await _png(),
        },
        changed: () => changed++,
      );
      for (final location in ["none", "bad", "throws"]) {
        artwork.of(location);
        await Future<void>.delayed(const Duration(milliseconds: 100));
        expect(artwork.of(location), isNull);
      }
      // A newer track replaces the cover still loading.
      artwork
        ..of("slow")
        ..of("none");
      await Future<void>.delayed(const Duration(milliseconds: 200));
      expect(changed, 0);
    });
  });
}

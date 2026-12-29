import "dart:io";

import "package:amped_wasabi/amped_wasabi.dart";
import "package:flutter/widgets.dart";
import "package:flutter_test/flutter_test.dart";

import "amped_modern_skin.dart";
import "wasabi_view_test.dart" show FakeHost;

Future<WasabiSkinPreviewController> _load(
  WidgetTester tester, {
  Directory? directory,
  WasabiHost? storage,
  Future<(String?, List<WasabiGammaSet>)> Function()? settings,
}) async {
  late WasabiSkinPreviewController controller;
  await tester.runAsync(() async {
    controller = WasabiSkinPreviewController(
      directory: directory ?? ampedModern,
      name: "Amped Modern",
      title: "Artist - Song",
      storage: storage,
      settings: settings ?? () async => (null, const <WasabiGammaSet>[]),
    );
    for (var i = 0; i < 100 && !controller.loaded && !controller.failed; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 50));
    }
  });
  addTearDown(controller.dispose);
  return controller;
}

void main() {
  group("WasabiPreviewHost", () {
    test("shows a made-up song and playlist and ignores the controls", () {
      final host = WasabiPreviewHost(title: "Artist - Song");
      expect(host.trackTitle, "Artist - Song");
      expect(host.playItemMetadata("ARTIST"), "Artist");
      expect(host.playItemMetadata("title"), "Song");
      expect(host.playItemMetadata("album"), "");
      expect(
        WasabiPreviewHost(title: "Plain").playItemMetadata("title"),
        "Plain",
      );
      expect(WasabiPreviewHost(title: "Plain").playItemMetadata("artist"), "");

      expect(host.playlistLength, 6);
      expect(host.playlistTitle(1), contains("Second"));
      expect(host.playlistItemLengthMs(0), 196000);
      expect(host.playlistCurrent, 0);
      expect(host.lengthMs, greaterThan(host.positionMs));
      expect(host.viewport.size, const Size(1024, 768));
      expect(host.layoutScale("main"), 1);
      expect(host.sliderValue("SEEK", null), 0.5);
      expect(host.isActive("PLAY", null), isFalse);
      expect(host.isContainerVisible("main"), isFalse);
      expect(host.isContainerActive("main"), isTrue);
      expect(host.playbackStatus, 1);
      expect(host.visRunning, isFalse);
      expect(host.visSamples, isNull);
      expect(host.albumArt, isNull);
      expect(host.timeRemaining, isFalse);
      expect(host.searchPlaylist("x"), isEmpty);
      expect(host.currentTrackRating, 0);
      expect(host.playlistItemRating(0), 0);
      expect(host.currentLayout("main"), isNull);
      expect(host.appRect, isNull);
      expect(host.windowOrigin("main"), isNull);
      expect(host.playlistLocation(0), "");
      expect(host.playlistMetadata(0, "artist"), "");
      expect(host.isPlaylistSelected(0), isFalse);

      // None of the controls throws or changes anything.
      host
        ..toggleTimeRemaining()
        ..seekTo(5)
        ..setSliderValue("VOLUME", null, 0.2, done: true)
        ..removePlaylistItem(0)
        ..clearPlaylist()
        ..movePlaylistItem(0, 1)
        ..rateCurrentTrack(3)
        ..ratePlaylistItem(0, 3)
        ..selectPlaylistItem(0, extend: false, toggle: false)
        ..playPlaylistItem(0)
        ..switchSkin("x")
        ..centerWindow("main")
        ..focusWindow("main")
        ..setContainerVisible("main", true)
        ..startVisualization()
        ..stopVisualization()
        ..clickVis()
        ..refreshAlbumArt()
        ..showAlbumArtMenu()
        ..showPlaylistMenu()
        ..openAlbumArtFolder()
        ..openPath("a", play: false)
        ..revealPath("a")
        ..openFolder("a")
        ..openExternal("a")
        ..activateApplication();
      expect(host.timeRemaining, isFalse);
    });

    test("a config value is kept and announced", () {
      final host = WasabiPreviewHost(title: "T");
      var heard = 0;
      host.addListener(() => heard++);
      const attribute = WasabiCfgAttrib("{x}", "y");
      expect(host.configValue(attribute), 0);
      host.setConfigValue(attribute, 7);
      expect(host.configValue(attribute), 7);
      expect(heard, 1);
    });

    test("resizing a layout rewrites its size", () {
      final layout = WasabiLayout(
        id: "normal",
        root: WasabiObject("layout", {"w": "1", "h": "1"}, const []),
        size: const Size(1, 1),
        region: null,
      );
      WasabiPreviewHost(
        title: "T",
      ).resizeLayout("main", layout, const Size(30.4, 40.6));
      expect(layout.root["w"], "30");
      expect(layout.root["h"], "41");
    });
  });

  group("WasabiSkinPreviewController", () {
    testWidgets("loads a skin, lists its options and flips them on request", (
      tester,
    ) async {
      final storage = FakeHost();
      final controller = await _load(tester, storage: storage);
      expect(controller.loaded, isTrue);
      expect(controller.failed, isFalse);
      expect(controller.host, isNotNull);
      expect(controller.scripts, isNotNull);
      expect(controller.themeDirty, isFalse);
      expect(controller.changed, isFalse);
      expect(controller.optionsDirty, isFalse);

      final options = controller.options;
      expect(options, isNotEmpty);
      var notified = 0;
      controller.addListener(() => notified++);

      Iterable<WasabiSkinOption> flat(List<WasabiSkinOption> list) sync* {
        for (final o in list) {
          yield o;
          yield* flat(o.children ?? const []);
        }
      }

      final option = flat(options).firstWhere((o) => o.checkable);
      final was = option.checked;
      controller.toggleOption(option);
      expect(option.checked, !was);
      expect(controller.optionsDirty, isTrue);
      expect(controller.changed, isTrue);
      expect(controller.pendingOptions[option.key], was ? "0" : "1");
      expect(notified, greaterThan(0));

      // Flipping it back is no change at all.
      controller.toggleOption(option);
      expect(controller.optionsDirty, isFalse);

      controller.toggleOption(option);
      expect(controller.pendingOptions, isNotEmpty);
      controller.commitOptions();
      expect(controller.optionsDirty, isFalse);
      expect(option.checked, !was);
      // Committing with nothing pending does nothing.
      controller.commitOptions();
      expect(controller.switches, isA<List<WasabiSkinOption>>());
    });

    testWidgets("color themes: changing the theme makes it dirty until saved", (
      tester,
    ) async {
      final controller = await _load(tester);
      final skin = controller.skin!;
      final other = skin.colorThemes.names.firstWhere(
        (n) => n != skin.colorThemes.current!.name,
      );
      await tester.runAsync(() => skin.colorThemes.select(other));
      expect(controller.themeDirty, isTrue);
      expect(controller.changed, isTrue);
      controller.markThemesSaved();
      expect(controller.themeDirty, isFalse);
      expect(controller.customThemes, isEmpty);
    });

    testWidgets("a skin that cannot be loaded fails", (tester) async {
      final empty = Directory.systemTemp.createTempSync("preview_empty");
      addTearDown(() => empty.deleteSync(recursive: true));
      final controller = await _load(tester, directory: empty);
      expect(controller.failed, isTrue);
      expect(controller.loaded, isFalse);
      expect(controller.themeDirty, isFalse);
      expect(controller.options, isEmpty);
      expect(controller.switches, isEmpty);
      controller.commitOptions();
    });

    testWidgets("WasabiSkinPreview shows the placeholder, then the skin", (
      tester,
    ) async {
      final controller = await _load(tester);
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: WasabiSkinPreview(controller: controller),
        ),
      );
      expect(find.byType(WasabiLayoutView), findsAtLeastNWidgets(2));

      final empty = Directory.systemTemp.createTempSync("preview_empty2");
      addTearDown(() => empty.deleteSync(recursive: true));
      final failing = await _load(tester, directory: empty);
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: WasabiSkinPreview(
            controller: failing,
            placeholder: const Text("loading"),
          ),
        ),
      );
      expect(find.text("loading"), findsOneWidget);
    });
  });
}

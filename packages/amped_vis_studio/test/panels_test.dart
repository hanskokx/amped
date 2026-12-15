import "dart:typed_data";
import "dart:ui" as ui;

import "package:amped_preset/amped_preset.dart";
import "package:amped_vis_studio/amped_vis_studio.dart";
import "package:amped_vis_studio/src/model/session.dart";
import "package:amped_vis_studio/src/panels/color_picker.dart";
import "package:amped_vis_studio/src/ui/fields.dart";
import "package:flutter/gestures.dart";
import "package:flutter/services.dart";
import "package:flutter/widgets.dart";
import "package:flutter_test/flutter_test.dart";

import "support.dart";

void main() {
  late FakeBackend backend;
  late StudioController controller;
  late StudioSession session;

  Future<void> start(
    WidgetTester tester, {
    String source = controlsPreset,
    StudioFeatures features = const StudioFeatures(tabs: true),
    FakeAudio? audio,
  }) async {
    backend = FakeBackend(
      features_: features,
      audio: audio,
      initial: StudioDocument(source: source, label: "c.ampvis"),
    );
    controller = StudioController(backend: backend);
    addTearDown(controller.dispose);
    session = controller.active!;
    await pumpStudio(tester, controller);
  }

  group("the settings", () {
    studioTest("each kind of control changes its value", (tester) async {
      await start(tester);
      // The toggle.
      await tester.tap(find.text("Glow"));
      await settle(tester, const Duration(milliseconds: 200));
      expect(session.document.values["glow"], 0);
      expect(find.text("Reset"), findsWidgets);

      // The slider, by a drag along it.
      final slider = find.byType(StudioSlider).last;
      await tester.drag(slider, const Offset(60, 0));
      await settle(tester, const Duration(milliseconds: 200));
      expect(session.document.values["ring"], greaterThan(50));

      // And by the keyboard.
      final before = session.document.values["ring"]!;
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pump();
      expect(session.document.values["ring"], greaterThanOrEqualTo(before));
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.home);
      await tester.sendKeyEvent(LogicalKeyboardKey.end);
      await settle(tester, const Duration(milliseconds: 200));

      // The choice.
      await tester.tap(find.text("soft"));
      await tester.pump(const Duration(milliseconds: 200));
      await tester.tap(find.text("hard"));
      await settle(tester, const Duration(milliseconds: 200));
      expect(session.document.values["mode"], 1);
      expect(find.text("hard"), findsOneWidget);
    });

    studioTest("the color picker sets a color by square, hue and hex", (
      tester,
    ) async {
      await start(tester);
      await tester.tap(find.byType(ColorControl));
      await tester.pump(const Duration(milliseconds: 100));
      final hex = find.byWidgetPredicate(
        (w) => w is EditableText && w.controller.text == "#102030",
      );
      expect(hex, findsOneWidget);

      final square = find.byWidgetPredicate(
        (w) =>
            w is CustomPaint && "${w.painter.runtimeType}" == "_SquarePainter",
      );
      final top = tester.getTopLeft(square);
      await tester.tapAt(top + const Offset(100, 20));
      await tester.pump(const Duration(milliseconds: 100));
      final picked = session.document.values["tint"];
      expect(picked, isNotNull);
      expect(picked, isNot(0x102030));

      // The hue strip.
      final strip = find.byWidgetPredicate(
        (w) => w is CustomPaint && "${w.painter.runtimeType}" == "_HuePainter",
      );
      final stripTop = tester.getTopLeft(strip);
      await tester.tapAt(stripTop + const Offset(40, 7));
      await tester.pump(const Duration(milliseconds: 100));
      expect(session.document.values["tint"], isNot(picked));

      // A typed color; half of one is ignored.
      await tester.enterText(
        find.byWidgetPredicate(
          (w) =>
              w is EditableText &&
              w.maxLines == 1 &&
              w.controller.text.startsWith("#"),
        ),
        "#ff0000",
      );
      await tester.pump(const Duration(milliseconds: 100));
      expect(session.document.values["tint"], 0xff0000);
      await tester.enterText(
        find.byWidgetPredicate(
          (w) => w is EditableText && w.controller.text.startsWith("#"),
        ),
        "#ff00",
      );
      await tester.pump(const Duration(milliseconds: 100));
      expect(session.document.values["tint"], 0xff0000);
      await tester.enterText(
        find.byWidgetPredicate(
          (w) => w is EditableText && w.controller.text.startsWith("#"),
        ),
        "#gggggg",
      );
      await tester.pump(const Duration(milliseconds: 100));
      expect(session.document.values["tint"], 0xff0000);

      // Clicking elsewhere closes it.
      await tester.tapAt(const Offset(5, 5));
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.text("#ff00"), findsNothing);
      await settle(tester, const Duration(milliseconds: 200));
    });

    studioTest("reset brings the preset's own settings back", (tester) async {
      await start(tester);
      await tester.tap(find.text("Glow"));
      await settle(tester, const Duration(milliseconds: 200));
      expect(session.settingsDiffer, isTrue);
      await tester.tap(find.text("Reset").last);
      await settle(tester, const Duration(milliseconds: 200));
      expect(session.document.values, isEmpty);
    });

    studioTest("the song title and its sample", (tester) async {
      await start(tester);
      await tester.tap(find.text("Show song title"));
      await tester.pump();
      expect(session.titleShown, isFalse);
      final field = find.byWidgetPredicate(
        (w) => w is EditableText && w.controller.text == defaultSampleTitle,
      );
      await tester.enterText(field, "Me - Mine");
      await tester.pump();
      expect(session.document.sampleTitle, "Me - Mine");
      session.setPaused(true);
      await tester.tap(find.text("Show again"));
      await tester.pump();
      expect(session.paused, isFalse);
      await settle(tester, const Duration(milliseconds: 200));
    });
  });

  group("the sound panel", () {
    studioTest("choosing a file, then turning sound on and setting volume", (
      tester,
    ) async {
      final audio = FakeAudio();
      await start(tester, audio: audio);
      backend.pickedSound = StudioFile(
        name: "beat.wav",
        size: 4096,
        read: () async => Uint8List(4096),
      );
      await tester.tap(find.text("Demo signal"));
      await tester.pump(const Duration(milliseconds: 200));
      await tester.tap(find.text("Choose audio file…"));
      await settle(tester, const Duration(milliseconds: 300));
      expect(audio.fileName, "beat.wav");
      expect(find.text("beat.wav"), findsWidgets);

      await tapLabel(tester, "Turn sound on");
      await tester.pump();
      expect(audio.audible, isTrue);
      expect(find.bySemanticsLabel("Turn sound off"), findsWidgets);
      final volume = find.byType(StudioSlider).first;
      await tester.drag(volume, const Offset(-40, 0));
      await tester.pump();
      expect(audio.volumes, isNotEmpty);

      // Back to the demo, then the microphone.
      await tester.tap(find.text("beat.wav").first);
      await tester.pump(const Duration(milliseconds: 200));
      await tester.tap(find.text("Demo signal").last);
      await tester.pump(const Duration(milliseconds: 200));
      expect(audio.source, SoundSource.demo);
      await tester.tap(find.text("Demo signal").first);
      await tester.pump(const Duration(milliseconds: 200));
      await tester.tap(find.text("Microphone"));
      await settle(tester, const Duration(milliseconds: 300));
      expect(audio.source, SoundSource.microphone);
      expect(
        find.textContaining("listening to your microphone"),
        findsOneWidget,
      );
    });
  });

  group("the preview", () {
    studioTest("pause, restart, full resolution and fullscreen", (
      tester,
    ) async {
      await start(tester);
      await tapLabel(tester, "Pause");
      expect(session.paused, isTrue);
      expect(find.text("Paused"), findsWidgets);
      await tapLabel(tester, "Play");
      expect(session.paused, isFalse);

      final loads = (session.renderer as ScriptRenderer).loads.length;
      await tapLabel(tester, "Restart");
      await tester.pump();
      expect((session.renderer as ScriptRenderer).loads.length, loads + 1);

      await tester.tap(find.text("Full resolution"));
      await tester.pump();
      expect(session.fullSize, isTrue);

      await tapLabel(tester, "Fullscreen");
      await tester.pump(const Duration(milliseconds: 200));
      expect(controller.maximized, isTrue);
      expect(find.bySemanticsLabel("Exit fullscreen"), findsWidgets);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pump(const Duration(milliseconds: 200));
      expect(controller.maximized, isFalse);
    });

    studioTest("a screen is as tall as the user drags it", (tester) async {
      await start(tester);
      final grip = find.byWidgetPredicate(
        (w) => w is CustomPaint && "${w.painter.runtimeType}" == "_GripPainter",
      );
      expect(grip, findsOneWidget);
      Focus.of(tester.element(grip)).requestFocus();
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pump();
      final first = controller.stageHeight;
      expect(first, isNotNull);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
      await tester.pump();
      expect(controller.stageHeight, lessThan(first!));
      await tester.sendKeyEvent(LogicalKeyboardKey.keyA);
      await tester.drag(grip, const Offset(0, 40));
      await tester.pump();
      // A double tap gives the picture's own proportions back.
      await tester.tap(grip);
      await tester.pump(const Duration(milliseconds: 50));
      await tester.tap(grip);
      await tester.pump();
      expect(controller.stageHeight, isNull);
      await tester.pump(const Duration(seconds: 1));
      await tester.pumpWidget(const SizedBox());
    });

    studioTest("a preset that doesn't load says where and offers the line", (
      tester,
    ) async {
      await start(tester, source: "amped-preset 1\nname: A\n\nbogus\n");
      expect(find.text("This preset doesn’t load"), findsOneWidget);
      expect(find.textContaining("Line 4, column 1"), findsOneWidget);
      final editor = _Editor();
      session.editor = editor;
      await tester.tap(find.text("Go to the line"));
      await tester.pump();
      expect(editor.went, isNotEmpty);
    });

    studioTest("a stopped preview offers a restart", (tester) async {
      await start(tester);
      final renderer = session.renderer as ScriptRenderer..failLoad = "Boom";
      session.restart();
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.text("The preview stopped"), findsOneWidget);
      renderer.failLoad = null;
      await tester.tap(find.text("Restart the preview"));
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.text("The preview stopped"), findsNothing);
    });

    studioTest("a picture is shown once a frame is drawn", (tester) async {
      await start(tester);
      await tester.runAsync(() async {
        for (var i = 0; i < 5; i++) {
          session.tick(0.05);
          await Future<void>.delayed(const Duration(milliseconds: 100));
        }
      });
      await tester.pump(const Duration(milliseconds: 100));
      expect(session.picture, isNotNull);
      expect(find.byType(CustomPaint), findsWidgets);
    });
  });

  group("the studio as an app", () {
    testWidgets("shows the studio with what a view needs around it", (
      tester,
    ) async {
      tester.view
        ..physicalSize = const Size(1300, 2000)
        ..devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      backend = FakeBackend(
        initial: StudioDocument(source: controlsPreset, label: "c.ampvis"),
      );
      controller = StudioController(backend: backend);
      addTearDown(controller.dispose);
      await tester.pumpWidget(StudioApp(controller: controller));
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.byType(StudioView), findsOneWidget);
      expect(find.text("Controls"), findsWidgets);
      await tester.pumpWidget(const SizedBox());
    });
  });

  group("the title's picture", () {
    testWidgets("a title is painted over the picture and masked for melting", (
      tester,
    ) async {
      await tester.runAsync(() async {
        final recorder = ui.PictureRecorder();
        final canvas = Canvas(recorder);
        const style = VisTitleStyle();
        paintVisTitle(
          canvas,
          const Rect.fromLTWH(0, 0, 400, 200),
          "A rather long artist name - and an equally long song title here",
          style,
          pixels: 2,
          origin: const Offset(3, 5),
        );
        // Too small a picture, or an invisible title, paint nothing.
        paintVisTitle(
          canvas,
          const Rect.fromLTWH(0, 0, 4, 4),
          "x",
          style,
          pixels: 1,
        );
        paintVisTitle(
          canvas,
          const Rect.fromLTWH(0, 0, 400, 200),
          "x",
          const VisTitleStyle(alpha: 0),
          pixels: 1,
        );
        // The same title again comes from the cache; a short one fits whole.
        paintVisTitle(
          canvas,
          const Rect.fromLTWH(0, 0, 400, 200),
          "Hi",
          style,
          pixels: 2,
        );
        paintVisTitle(
          canvas,
          const Rect.fromLTWH(0, 0, 400, 200),
          "Hi",
          style,
          pixels: 2,
        );
        paintVisTitle(
          canvas,
          const Rect.fromLTWH(0, 0, 100, 100),
          "Hi there friend",
          style,
          pixels: 2,
        );
        recorder.endRecording().dispose();

        final mask = await visTitleMask("Song", size: 20, pictureWidth: 300);
        expect(mask.title, "Song");
        expect(mask.alpha.any((a) => a > 0), isTrue);
        expect(mask.width * mask.height, mask.alpha.length);
      });
    });

    test("the title's text is as large as the style says, but readable", () {
      const style = VisTitleStyle(size: 0.1);
      expect(visTitleFontSize(style, shortestSide: 200), 20);
      expect(visTitleFontSize(style, shortestSide: 20), visTitleMinSize);
      const where = Rect.fromLTWH(0, 0, 400, 200);
      final box = visTitleRect(
        where,
        const Size(100, 20),
        const VisTitleStyle(),
        margin: 4,
      );
      expect(where.contains(box.center), isTrue);
    });
  });
}

class _Editor implements EditorHandle {
  final List<(int, int)> went = [];

  @override
  void goTo(int line, int column) => went.add((line, column));

  @override
  void focus() {}
}

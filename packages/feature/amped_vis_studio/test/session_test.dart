import "package:amped_preset/amped_preset.dart";
import "package:amped_vis_studio/amped_vis_studio.dart";
import "package:amped_vis_studio/src/model/session.dart";
import "package:amped_vis_studio/src/model/toast.dart";
import "package:flutter/widgets.dart";
import "package:flutter_test/flutter_test.dart";

import "support.dart";

const _head = "amped-preset 1\nname: A\nauthor: B\ntitle: on\n\n";
const _shape = "[shape s]\npoints: 4\n";
const _controls =
    'slider ring "Ring" 10..100 = 50\ntoggle glow "Glow" = on\n\n';

class _Editor implements EditorHandle {
  final List<(int, int)> went = [];
  int focused = 0;

  @override
  void goTo(int line, int column) => went.add((line, column));

  @override
  void focus() => focused++;
}

void main() {
  late FakeBackend backend;
  late StudioController controller;

  Future<StudioSession> open({String? source}) async {
    backend = FakeBackend(
      initial: StudioDocument(
        source: source ?? "$_head$_controls$_shape",
        label: "a.ampvis",
      ),
    );
    controller = StudioController(backend: backend);
    addTearDown(controller.dispose);
    return controller.active!;
  }

  ScriptRenderer rendererOf(StudioSession s) => s.renderer as ScriptRenderer;

  group("checking the code", () {
    testWidgets("a preset that loads is started with its settings", (
      tester,
    ) async {
      final s = await open();
      await tester.pump();
      expect(s.error, isNull);
      expect(s.preset!.name, "A");
      expect(rendererOf(s).loads, hasLength(1));
      expect(s.titleShown, isTrue);
      expect(s.settingsDiffer, isFalse);
    });

    testWidgets("an error is shown at once when a document opens", (
      tester,
    ) async {
      final s = await open(source: "amped-preset 1\nname: A\n\nbogus\n");
      expect(s.error, isNotNull);
      expect(s.status, contains("doesn’t load"));
      expect(s.statusKind, StatusKind.failed);
      final panel = s.panel!;
      expect(panel.heading, "This preset doesn’t load");
      expect(panel.canGo, isTrue);
      expect(panel.excerpt, contains("^"));
      expect(panel.after, isNull);
      expect(s.document.code.errorPlace, isNotNull);

      final editor = _Editor();
      s.editor = editor;
      s.goToError();
      expect(editor.went.single.$1, s.error!.line);
    });

    testWidgets("typing an error waits, then says it, and fixing clears it", (
      tester,
    ) async {
      final s = await open();
      final good = s.document.text;
      s.document.code.text = "$good\nbogus line\n";
      await tester.pump(const Duration(milliseconds: 350));
      expect(s.error, isNull, reason: "typing hasn't rested yet");
      await tester.pump(const Duration(milliseconds: 600));
      expect(s.error, isNotNull);
      expect(s.panel!.after, contains("comes back"));

      s.document.code.text = good;
      await tester.pump(const Duration(milliseconds: 400));
      expect(s.error, isNull);
      expect(s.panel, isNull);
      expect(s.status, "");
      expect(s.document.code.errorPlace, isNull);
    });

    testWidgets("leaving the editor says a waiting error at once", (
      tester,
    ) async {
      final s = await open();
      s.editorBlurred();
      expect(s.error, isNull);
      s.document.code.text = "${s.document.text}\nbogus\n";
      await tester.pump(const Duration(milliseconds: 350));
      s.editorBlurred();
      expect(s.error, isNotNull);
      await tester.pump(const Duration(seconds: 3));
    });

    testWidgets("goToError does nothing without an error", (tester) async {
      final s = await open();
      final editor = _Editor();
      s.editor = editor..focus();
      s.goToError();
      expect(editor.went, isEmpty);
    });

    testWidgets("a comment doesn't restart the preview, a change does", (
      tester,
    ) async {
      final s = await open();
      await tester.pump();
      final renderer = rendererOf(s);
      s.document.code.text = "${s.document.text}\n// hello\n";
      await tester.pump(const Duration(milliseconds: 400));
      expect(renderer.loads, hasLength(1));
      s.document.code.text = s.document.text.replaceFirst(
        "points: 4",
        "points: 8",
      );
      await tester.pump(const Duration(milliseconds: 400));
      expect(renderer.loads, hasLength(2));
    });

    testWidgets("a preset near the limit warns", (tester) async {
      final terms = List.filled(12, "sin(i*3)*cos(i*5)").join("+");
      final shapes = [
        for (final n in ["a", "b"])
          "[shape $n]\npoints: 4096\nx = $terms\ny = i\n",
      ].join();
      final s = await open(source: "amped-preset 1\nname: Heavy\n$shapes");
      expect(s.error, isNull);
      expect(s.statusKind, StatusKind.warning);
      expect(s.status, contains("close to the limit"));
      expect(s.status, contains("802,816 of 1,000,000"));
    });
  });

  group("formatting", () {
    testWidgets("lays the code out and says so", (tester) async {
      final s = await open(
        source:
            'amped-preset 1\nname:   A\n\nslider   wide  "Ring   size"   1 .. 9=4\n'
            "[shape s]\npoints:   4\n",
      );
      s.document.code.selection = const TextSelection.collapsed(offset: 5);
      s.format();
      expect(s.document.text, isNot(contains("name:   A")));
      expect(controller.toasts.last.title, "Formatted");
      s.format();
      expect(controller.toasts.last.title, "Already formatted");
    });

    testWidgets("won't format code with an error", (tester) async {
      final s = await open(source: "amped-preset 1\nname: A\n\nbogus\n");
      s.format();
      expect(controller.toasts.last.kind, ToastKind.warning);
      expect(controller.toasts.last.title, "Can’t format yet");
    });
  });

  group("settings", () {
    testWidgets("a setting restarts the preview with its value", (
      tester,
    ) async {
      final s = await open();
      await tester.pump();
      final control = s.preset!.controls.first;
      expect(s.valueOf(control), 50);
      s.set(control.id, 70);
      s.set(control.id, 75);
      await tester.pump(const Duration(milliseconds: 100));
      final renderer = rendererOf(s);
      expect(renderer.loads, hasLength(2));
      expect((renderer.loads.last.$2! as Map)["ring"], 75);
      expect(s.valueOf(control), 75);
      expect(s.settingsDiffer, isTrue);

      // A value the control can't take falls back to its own.
      s.document.values[control.id] = 1000;
      expect(s.valueOf(control), 50);

      s.resetSettings();
      expect(s.document.values, isEmpty);
      expect(s.settingsDiffer, isFalse);
      await tester.pump();
      expect(renderer.loads, hasLength(3));
    });

    testWidgets("the title's switch is sent as a boolean", (tester) async {
      final s = await open();
      await tester.pump();
      s.time = 3;
      s.setTitleShown(value: false);
      expect(s.titleShown, isFalse);
      expect(s.songStart, 3);
      await tester.pump(const Duration(milliseconds: 100));
      expect(
        (rendererOf(s).loads.last.$2! as Map)[PresetVisPlugin.titleKey],
        false,
      );
      expect(s.settingsDiffer, isTrue);
    });

    testWidgets("the sample title and replaying it", (tester) async {
      final s = await open();
      s.time = 5;
      s.setSampleTitle("Someone - Something");
      expect(s.document.sampleTitle, "Someone - Something");
      expect(s.songStart, 5);
      s.time = 9;
      s.setPaused(true);
      s.replayTitle();
      expect(s.songStart, 9);
      expect(s.paused, isFalse);
    });

    testWidgets("settings count as unsaved changes when the host says so", (
      tester,
    ) async {
      backend = FakeBackend(
        features_: const StudioFeatures(tabs: true, trackSettings: true),
        initial: StudioDocument(source: "$_head$_shape", label: "a.ampvis"),
      );
      controller = StudioController(backend: backend);
      addTearDown(controller.dispose);
      final s = controller.active!;
      expect(s.document.unsaved, isFalse);
      s.set("ring", 3);
      expect(s.document.unsaved, isTrue);
      await tester.pump(const Duration(milliseconds: 100));
    });
  });

  group("the preview", () {
    testWidgets("a failed load stops the preview, and restart tries again", (
      tester,
    ) async {
      final s = await open();
      final renderer = rendererOf(s);
      renderer.failLoad = "no luck";
      s.restart();
      await tester.pump();
      expect(s.stopped, "no luck");
      expect(s.panel!.heading, "The preview stopped");
      expect(s.panel!.canRetry, isTrue);
      expect(s.panel!.help, contains("Restart the preview"));

      renderer.failLoad = null;
      s.restart();
      await tester.pump();
      expect(s.stopped, isNull);
      expect(s.panel, isNull);
    });

    testWidgets("a load that never answers is given up on", (tester) async {
      final s = await open();
      final renderer = rendererOf(s);
      renderer.hang = true;
      s.restart();
      await tester.pump(const Duration(seconds: 5));
      expect(renderer.abandoned, 1);
      expect(s.stopped, contains("more than 4 seconds"));
      expect(s.panel!.help, contains("Make the preset do less"));
    });

    testWidgets("a stopped preview comes back when the code changes", (
      tester,
    ) async {
      final s = await open();
      final renderer = rendererOf(s)..failLoad = "broken";
      s.restart();
      await tester.pump();
      renderer.failLoad = null;
      s.document.code.text = s.document.text.replaceFirst(
        "points: 4",
        "points: 6",
      );
      await tester.pump(const Duration(milliseconds: 400));
      expect(s.stopped, isNull);
    });

    testWidgets("an error in the code hides a stopped preview's panel", (
      tester,
    ) async {
      final s = await open();
      rendererOf(s).failLoad = "oops";
      s.restart();
      await tester.pump();
      s.check(showNow: true);
      s.document.code.text = "amped-preset 1\nbogus";
      s.check(showNow: true);
      expect(s.panel!.heading, "This preset doesn’t load");
      // Failing again while there is an error leaves its panel alone.
      s.restart();
      await tester.pump();
      expect(s.panel!.heading, "This preset doesn’t load");
    });

    testWidgets("frames are drawn as time passes", (tester) async {
      final s = await open();
      final renderer = rendererOf(s);
      s.stageSize = const Size(400, 200);
      s.pixelRatio = 1;
      await tester.pump();
      await tester.runAsync(() async {
        s.tick(0.02);
        await Future<void>.delayed(const Duration(milliseconds: 200));
      });
      expect(renderer.requests, hasLength(1));
      expect(renderer.requests.single.width, 400);
      expect(renderer.requests.single.height, 200);
      expect(s.picture, isNotNull);
      expect(s.frameNumber, 1);
      expect(s.stats, contains("400 × 200"));
      expect(s.stats, contains("ms a frame"));
      expect(s.time, closeTo(0.02, 1e-9));
    });

    testWidgets("a paused preview draws once, and only when asked", (
      tester,
    ) async {
      final s = await open();
      final renderer = rendererOf(s);
      await tester.pump();
      s.setPaused(true);
      expect(s.stats, "Paused");
      expect(controller.audio.paused, isTrue);
      await tester.runAsync(() async {
        s.tick(0.1);
        await Future<void>.delayed(const Duration(milliseconds: 50));
      });
      expect(renderer.requests, isEmpty);
      expect(s.time, 0);
      s.setFullSize(value: true);
      expect(s.fullSize, isTrue);
      await tester.runAsync(() async {
        s.tick(0.1);
        await Future<void>.delayed(const Duration(milliseconds: 200));
      });
      expect(renderer.requests, hasLength(1));
      expect(s.time, 0);
      s.restart();
      expect(s.time, 0);
    });

    testWidgets("a frame that fails stops the preview", (tester) async {
      final s = await open();
      final renderer = rendererOf(s)..failFrame = "bad frame";
      await tester.pump();
      await tester.runAsync(() async {
        s.tick(0.1);
        await Future<void>.delayed(const Duration(milliseconds: 50));
      });
      expect(s.stopped, "bad frame");
      // Nothing is drawn while it is stopped.
      renderer.requests.clear();
      s.tick(0.1);
      expect(renderer.requests, isEmpty);
    });

    testWidgets("smooth drawing steps down for slow frames and back up", (
      tester,
    ) async {
      final s = await open();
      final renderer = rendererOf(s)..milliseconds = 40;
      s.stageSize = const Size(1920, 1080);
      await tester.pump();
      Future<void> frames(int n) => tester.runAsync(() async {
        for (var i = 0; i < n; i++) {
          s.tick(0.05);
          await Future<void>.delayed(const Duration(milliseconds: 30));
        }
      });
      await frames(35);
      final slow = renderer.requests.last.width;
      expect(slow, lessThan(960));
      renderer.milliseconds = 1;
      await frames(35);
      expect(renderer.requests.last.width, greaterThan(slow));
      s.forgetSpeed();
    });

    testWidgets("a title gets a mask for the next frame", (tester) async {
      final s = await open();
      final renderer = rendererOf(s)..title = "Song";
      s.stageSize = const Size(400, 200);
      await tester.pump();
      await tester.runAsync(() async {
        for (var i = 0; i < 4; i++) {
          s.tick(0.05);
          await Future<void>.delayed(const Duration(milliseconds: 150));
        }
      });
      expect(s.pictureTitle, "Song");
      expect(renderer.requests.any((r) => r.mask != null), isTrue);
    });

    testWidgets("a tab at the back stops its watch, and resumes in front", (
      tester,
    ) async {
      final s = await open();
      final renderer = rendererOf(s)..hang = true;
      s.restart();
      s.setActive(value: false);
      s.setActive(value: false);
      await tester.pump(const Duration(seconds: 6));
      expect(renderer.abandoned, 0);
      s.setActive(value: true);
      await tester.pump(const Duration(seconds: 5));
      expect(renderer.abandoned, 1);
    });

    testWidgets("reduced motion starts the preview paused", (tester) async {
      backend = _Calm(
        StudioDocument(source: "$_head$_shape", label: "a.ampvis"),
      );
      controller = StudioController(backend: backend);
      addTearDown(controller.dispose);
      expect(controller.active!.paused, isTrue);
      expect(controller.active!.once, isTrue);
    });
  });
}

class _Calm extends FakeBackend {
  _Calm(StudioDocument document) : super(initial: document);

  @override
  bool get prefersReducedMotion => true;
}

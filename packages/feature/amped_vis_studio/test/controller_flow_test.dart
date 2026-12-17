import "dart:typed_data";

import "package:amped_vis_studio/amped_vis_studio.dart";
import "package:amped_vis_studio/src/model/toast.dart";
import "package:flutter_test/flutter_test.dart";

import "support.dart";

StudioFile soundFile(String name, {int size = 4096, bool isAudio = false}) =>
    StudioFile(
      name: name,
      size: size,
      isAudio: isAudio,
      read: () async => Uint8List(size),
    );

void main() {
  late FakeBackend backend;
  late StudioController controller;
  late FakeAudio audio;

  StudioController start({
    FakeBackend? with_,
    StudioFeatures? features,
    StudioDocument? initial,
    String? notice,
  }) {
    audio = FakeAudio();
    backend =
        with_ ??
        FakeBackend(
          features_: features,
          initial: initial,
          notice: notice,
          audio: audio,
        );
    controller = StudioController(backend: backend);
    addTearDown(controller.dispose);
    return controller;
  }

  StudioDocument doc(String name, {String? file}) => StudioDocument(
    source: FakeBackend.sourceFor(name),
    label: "$name.ampvis",
    file: file,
  );

  group("starting", () {
    test("opens the first document and says a draft came back", () {
      start(initial: doc("Draft"), notice: "From yesterday.");
      expect(controller.sessions, hasLength(1));
      expect(controller.toasts.single.title, "Draft restored");
      expect(controller.toasts.single.message, "From yesterday.");
    });

    test("starts expanded where the host says so", () {
      start(features: const StudioFeatures(startExpanded: true));
      expect(controller.expanded, isTrue);
    });

    test("toasts can be dismissed", () {
      start(notice: "x");
      final toast = controller.toasts.single;
      controller.dismiss(toast);
      expect(controller.toasts, isEmpty);
      controller.dismiss(toast);
    });
  });

  group("host events", () {
    test("dragging, a changed draft and leaving fullscreen", () async {
      start();
      backend.draggingController.add(true);
      await pumpEventQueue();
      expect(controller.dropping, isTrue);
      backend.draggingController.add(false);
      await pumpEventQueue();
      expect(controller.dropping, isFalse);

      backend.elsewhereController.add(null);
      await pumpEventQueue();
      expect(controller.keptElsewhere, isTrue);
      controller.resolveElsewhere(keepMine: true);
      expect(controller.keptElsewhere, isFalse);
      expect(backend.lastKeepMine, isTrue);

      await controller.toggleMaximized();
      expect(controller.maximized, isTrue);
      backend.fullscreenController.add(false);
      await pumpEventQueue();
      expect(controller.maximized, isFalse);
      // Leaving when it wasn't maximized changes nothing.
      backend.fullscreenController.add(false);
      await pumpEventQueue();
      expect(controller.maximized, isFalse);
    });

    test("maximizing and restoring asks the host for fullscreen", () async {
      start();
      await controller.toggleMaximized();
      await controller.toggleMaximized();
      expect(backend.events, ["fullscreen true", "fullscreen false"]);
    });
  });

  group("opening files", () {
    test("a file with a name that isn't a preset's is turned away", () async {
      start();
      await controller.openFile(soundFile("notes.txt"));
      expect(controller.toasts.single.title, "Can’t open that file");
    });

    test("a file that can't be read is told of", () async {
      start();
      await controller.openFile(
        StudioFile(
          name: "x.ampvis",
          size: 10,
          read: () async => throw StateError("gone"),
        ),
      );
      expect(controller.toasts.single.title, "Can’t read that file");
    });

    test("choosing a file opens it, and choosing none doesn't", () async {
      start();
      await controller.chooseFile();
      expect(controller.sessions, isEmpty);
      backend.pickedPreset = presetFile(
        "mine.ampvis",
        FakeBackend.sourceFor("Mine"),
      );
      await controller.chooseFile();
      expect(controller.active!.document.stem, "mine");
    });

    test("a preset the host can't open is skipped", () async {
      start(with_: _Closed());
      await controller.openPreset(const StudioPresetItem(id: "a", name: "A"));
      expect(controller.sessions, isEmpty);
    });

    test("a dropped sound plays, where sound files are allowed", () async {
      start();
      await controller.dropped(soundFile("beat.mp3"));
      expect(audio.fileName, "beat.mp3");
      expect(audio.source, SoundSource.file);
      await controller.dropped(soundFile("beat", isAudio: true));
      expect(audio.fileName, "beat");
    });

    test(
      "a dropped sound is turned away where there are no sound files",
      () async {
        start(features: const StudioFeatures(soundFiles: false));
        await controller.dropped(soundFile("beat.mp3"));
        expect(controller.toasts.single.message, contains("neither a preset"));
      },
    );
  });

  group("one document at a time", () {
    const features = StudioFeatures();

    test("the first document opens in front", () async {
      start(features: features);
      await controller.openDocument(doc("One"));
      expect(controller.sessions, hasLength(1));
    });

    test("a document takes the place of one with nothing unsaved", () async {
      start(features: features, initial: doc("One"));
      final first = controller.active!;
      first.document.sampleTitle = "Mine - Mine";
      await controller.openDocument(doc("Two"));
      expect(controller.sessions, hasLength(1));
      expect(controller.active, isNot(first));
      expect(controller.active!.document.sampleTitle, "Mine - Mine");
      expect(backend.events, contains("closed One.ampvis"));
    });

    test("asks first when that drops work, and cancel keeps it", () async {
      start(features: features, initial: doc("One"));
      final first = controller.active!;
      first.document.code.text = "${first.document.text}\n# more\n";
      final opening = controller.openDocument(doc("Two"));
      await pumpEventQueue();
      expect(controller.question!.title, "Keep your changes?");
      // Another file dropped meanwhile is left alone.
      await controller.openDocument(doc("Three"));
      controller.answer("cancel");
      await opening;
      expect(controller.active, first);
    });

    test("can download the changes first", () async {
      start(features: features, initial: doc("One"));
      final first = controller.active!;
      first.document.code.text = "${first.document.text}\n# more\n";
      final opening = controller.openDocument(doc("Two"));
      await pumpEventQueue();
      controller.answer("download");
      await opening;
      expect(backend.events, contains("download One.ampvis"));
      expect(controller.active!.document.label, "Two.ampvis");
    });

    test("can discard the changes", () async {
      start(features: features, initial: doc("One"));
      final first = controller.active!;
      first.document.code.text = "${first.document.text}\n# more\n";
      final opening = controller.openDocument(doc("Two"));
      await pumpEventQueue();
      controller.answer("discard");
      await opening;
      expect(controller.active!.document.label, "Two.ampvis");
    });

    test("a new question answers the old one with cancel", () async {
      start();
      final first = controller.ask(
        const StudioQuestion(title: "A", body: "a", choices: []),
      );
      final second = controller.ask(
        const StudioQuestion(title: "B", body: "b", choices: []),
      );
      expect(await first, "cancel");
      expect(controller.question!.title, "B");
      controller.answer("ok");
      expect(await second, "ok");
      expect(controller.question, isNull);
      // Answering nothing is harmless.
      controller.answer("late");
    });
  });

  group("sound", () {
    test("choosing a sound plays it, and cancelling does nothing", () async {
      start();
      await controller.chooseSound();
      expect(audio.hasFile, isFalse);
      backend.pickedSound = soundFile("a.wav");
      await controller.chooseSound();
      expect(audio.hasFile, isTrue);
      expect(controller.soundStatus, contains("silently"));
      await audio.setAudible(true);
      expect(controller.soundStatus, contains("hearing"));
    });

    test("a sound that is too big or can't be decoded is said so", () async {
      start();
      await controller.openSound(
        StudioFile(
          name: "huge.wav",
          size: 101 * 1024 * 1024,
          read: () async => Uint8List(0),
        ),
      );
      expect(controller.soundStatus, contains("over 100 MB"));

      audio.decodeFails = true;
      await controller.openSound(soundFile("bad.wav"));
      expect(controller.soundStatus, contains("couldn’t decode bad.wav"));

      controller.clearSoundNote();
      expect(controller.soundStatus, isNot(contains("couldn’t decode")));
    });

    test("a file too short for the engine is not taken", () async {
      start();
      await controller.openSound(soundFile("tiny.wav", size: 10));
      expect(controller.soundStatus, contains("couldn’t decode"));
    });

    test("the microphone, granted and denied", () async {
      start();
      await controller.useMicrophone();
      expect(audio.source, SoundSource.microphone);
      expect(controller.soundStatus, contains("microphone"));

      start(with_: FakeBackend(audio: FakeAudio(microphone: false)));
      await controller.useMicrophone();
      expect(controller.soundStatus, contains("couldn’t be used"));
    });

    test("the app's own sound is followed in silence", () {
      start();
      audio.use(SoundSource.live);
      expect(controller.soundStatus, contains("follows the track"));
    });

    test("where sound can't be heard it says only that it is silent", () {
      start(with_: FakeBackend(audio: FakeAudio(hear: false)));
      expect(
        controller.soundStatus,
        "The preview reacts to this sound silently.",
      );
    });
  });

  group("keeping the work", () {
    test("saves quietly, or says why not", () async {
      start(initial: doc("One"));
      final session = controller.active!;
      expect(await controller.save(session, quiet: true), isTrue);
      expect(controller.toasts, isEmpty);
      backend.saves = false;
      expect(await controller.save(session), isFalse);
      expect(controller.toasts.last.message, "That couldn’t be saved.");
    });

    test("in a browser it says where it was kept", () async {
      start(features: const StudioFeatures(), initial: doc("One"));
      await controller.save(controller.active!);
      expect(controller.toasts.last.message, "Saved in this browser.");
      backend.saves = false;
      await controller.save(controller.active!);
      expect(
        controller.toasts.last.message,
        "This browser wouldn’t keep it.",
      );
    });

    test("a download counts as saved", () async {
      start(initial: doc("One"));
      final session = controller.active!;
      session.document.code.text = "${session.document.text}\n# x\n";
      expect(session.document.unsaved, isTrue);
      await controller.download(session);
      expect(backend.events, contains("download One.ampvis"));
      expect(session.document.unsaved, isFalse);
    });

    test("opening in the app tells what came of it", () async {
      start(initial: doc("One"));
      final session = controller.active!;
      backend.appOpen = StudioAppOpen.opened;
      await controller.openInApp(session);
      expect(controller.toasts, isEmpty);
      backend.appOpen = StudioAppOpen.openedWithoutDocument;
      await controller.openInApp(session);
      expect(controller.toasts.last.message, contains("too large to send"));
      backend.appOpen = StudioAppOpen.unavailable;
      await controller.openInApp(session);
      expect(controller.toasts.last.title, "Amped didn’t open");
    });

    test("wrapping lines is the host's to remember", () {
      start();
      controller.setWrapLines(true);
      expect(backend.wrap, isTrue);
      expect(controller.wrapLines, isTrue);
    });
  });

  group("tabs", () {
    test("closing a tab selects its neighbor", () async {
      start();
      await controller.openPreset(const StudioPresetItem(id: "a", name: "A"));
      await controller.openPreset(const StudioPresetItem(id: "b", name: "B"));
      await controller.openPreset(const StudioPresetItem(id: "c", name: "C"));
      controller.select(1);
      expect(controller.activeIndex, 1);
      controller.select(1);
      controller.select(9);
      controller.select(-1);
      expect(controller.activeIndex, 1);

      controller.discard(controller.sessions[0]);
      expect(controller.activeIndex, 0);
      expect(controller.active!.document.label, "b.ampvis");
      controller.discard(controller.sessions[1]);
      expect(controller.active!.document.label, "b.ampvis");
      // A tab that is already gone is ignored.
      final gone = controller.sessions.first;
      controller.discard(gone);
      controller.discard(gone);
      await Future<void>.delayed(const Duration(milliseconds: 100));
      expect(controller.active, isNull);
    });

    test("every tab keeps the same key for a part of the layout", () async {
      start(initial: doc("One"));
      final session = controller.active!;
      expect(
        controller.morphKey(session, "preview"),
        controller.morphKey(session, "preview"),
      );
      expect(
        controller.morphKey(session, "preview"),
        isNot(controller.morphKey(session, "editor")),
      );
    });
  });

  group("the layout", () {
    test("the preview's height and the editor's share are held", () {
      start();
      controller.setStageHeight(240);
      expect(controller.stageHeight, 240);
      controller.setEditorShare(0.1);
      expect(controller.editorShare, 0.25);
      controller.setEditorShare(0.9);
      expect(controller.editorShare, 0.75);
    });

    test("the drawer and the reference open and close", () {
      start();
      controller.setDrawer(open: true);
      controller.setReference(open: true);
      expect(controller.drawerOpen && controller.referenceOpen, isTrue);
      controller.setDrawer(open: false);
      controller.setReference(open: false);
      expect(controller.drawerOpen || controller.referenceOpen, isFalse);
    });

    test("expanding and leaving the expanded layout, in turn", () async {
      start();
      await controller.toggleExpanded();
      expect(controller.expanded, isTrue);
      expect(controller.drawerOpen, isFalse);
      expect(controller.morphGeneration, 1);
      // A second request while one is going is ignored.
      final first = controller.toggleExpanded();
      await controller.toggleExpanded();
      await first;
      expect(controller.expanded, isFalse);
      expect(controller.drawerLeaving, isFalse);
      expect(controller.morphGeneration, 2);
      expect(backend.events, ["expanded true", "expanded false"]);
    });

    test("leaving the expanded layout with the drawer already open", () async {
      start(features: const StudioFeatures(startExpanded: true));
      controller.setDrawer(open: true);
      await controller.toggleExpanded();
      expect(controller.expanded, isFalse);
    });

    test("json copies what the preview is given", () {
      expect(
        StudioController.json({"a": 1, "b": true}),
        {"a": 1, "b": true},
      );
    });
  });
}

class _Closed extends FakeBackend {
  @override
  Future<StudioDocument?> open(StudioPresetItem item) async => null;
}

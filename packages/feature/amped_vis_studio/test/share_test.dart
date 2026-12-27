import "package:amped_vis_studio/amped_vis_studio.dart";
import "package:amped_vis_studio/src/model/toast.dart";
import "package:flutter_test/flutter_test.dart";

import "support.dart";

void main() {
  const shared = SharedPreset(
    source: "amped-preset 1\nname: Shared\n",
    file: "theirs.ampvis",
    values: {"glow": 40},
  );

  late FakeBackend backend;
  late StudioController controller;

  setUp(() {
    backend = FakeBackend(
      features_: const StudioFeatures(share: true),
      initial: StudioDocument(
        source: "amped-preset 1\nname: Mine\n",
        label: "mine.ampvis",
      ),
    );
    controller = StudioController(backend: backend);
    addTearDown(controller.dispose);
  });

  Future<void> arrive() async {
    backend.linkController.add(shared);
    await pumpEventQueue();
  }

  test("opens a shared preset with its settings", () async {
    await arrive();
    final document = controller.active!.document;
    expect(document.text, shared.source);
    expect(document.label, "theirs.ampvis");
    expect(document.values, {"glow": 40});
    expect(controller.toasts.single.title, "Shared preset opened");
  });

  test("asks before a link replaces unsaved work", () async {
    final mine = controller.active!.document;
    mine.code.text = "${mine.text}// note\n";
    await arrive();
    expect(controller.question?.title, "Keep your changes?");

    controller.answer("cancel");
    await pumpEventQueue();
    expect(controller.active!.document, mine);
    expect(controller.toasts, isEmpty);
  });

  test("says when a link can't be read", () async {
    backend.linkController.addError(const FormatException("broken"));
    await pumpEventQueue();
    expect(controller.toasts.single.kind, ToastKind.error);
    expect(controller.active!.document.label, "mine.ampvis");
  });

  group("a link, where the app can be opened", () {
    setUp(() {
      backend = FakeBackend(
        features_: const StudioFeatures(share: true, openInApp: true),
      );
      controller = StudioController(backend: backend);
      addTearDown(controller.dispose);
    });

    for (final result in StudioAppOpen.values) {
      test("shows it here at once, and offers the app: $result", () async {
        backend.appOpen = result;
        await arrive();
        expect(controller.active!.document.text, shared.source);
        expect(backend.events, contains("app theirs.ampvis"));
        expect(controller.question, isNull);
        expect(
          controller.toasts.any((t) => t.title == "Also opened in Amped"),
          result == StudioAppOpen.opened,
        );
      });
    }
  });

  group("a link the studio starts with", () {
    StudioController start(StudioDocument kept) {
      backend = FakeBackend(
        features_: const StudioFeatures(share: true),
        initialLink: shared,
        initial: kept,
      );
      final started = StudioController(backend: backend);
      addTearDown(started.dispose);
      return started;
    }

    StudioDocument mine({String? saved}) => StudioDocument(
      source: "amped-preset 1\nname: Mine\n",
      saved: saved,
      label: "mine.ampvis",
    );

    test("is what it shows, with nothing before it", () async {
      final started = start(mine());
      expect(started.sessions.single.document.text, shared.source);
      await pumpEventQueue();
      expect(started.sessions, hasLength(1));
      expect(started.toasts.single.title, "Shared preset opened");
    });

    test("waits behind unsaved work, which is asked about", () async {
      final started = start(mine(saved: "other"));
      expect(started.active!.document.label, "mine.ampvis");
      await pumpEventQueue();
      expect(started.question?.title, "Keep your changes?");
    });
  });

  for (final (result, kind, title) in [
    (StudioShare.copied, ToastKind.success, "Link copied"),
    (StudioShare.inAddressBar, ToastKind.info, "Link ready"),
    (StudioShare.failed, ToastKind.error, "Can’t make a link"),
  ]) {
    test("says what came of sharing: ${result.name}", () async {
      backend.shared = result;
      await controller.share(controller.active!);
      expect(backend.events, contains("share mine.ampvis"));
      expect(controller.toasts.single.kind, kind);
      expect(controller.toasts.single.title, title);
    });
  }
}

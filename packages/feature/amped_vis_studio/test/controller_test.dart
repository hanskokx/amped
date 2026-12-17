import "package:amped_vis_studio/amped_vis_studio.dart";
import "package:amped_vis_studio/src/model/session.dart";
import "package:amped_vis_studio/src/model/toast.dart";
import "package:flutter_test/flutter_test.dart";

import "support.dart";

void main() {
  late FakeBackend backend;
  late StudioController controller;
  var emptied = 0;

  setUp(() {
    emptied = 0;
    backend = FakeBackend();
    controller = StudioController(backend: backend, onEmpty: () => emptied++);
    addTearDown(controller.dispose);
  });

  Future<StudioSession> openA([String name = "A"]) async {
    await controller.openPreset(StudioPresetItem(id: name, name: name));
    return controller.active!;
  }

  test("opens a preset in a tab of its own, and not twice", () async {
    final a = await openA();
    final b = await openA("B");
    expect(controller.sessions, [a, b]);
    expect(controller.active, b);

    await controller.openPreset(const StudioPresetItem(id: "A", name: "A"));
    expect(controller.sessions, hasLength(2));
    expect(controller.active, a);
  });

  test("only the tab in front is active", () async {
    final a = await openA();
    final b = await openA("B");
    expect([a.active, b.active], [false, true]);
    controller.select(0);
    expect([a.active, b.active], [true, false]);
  });

  test("closes a tab that has nothing unsaved, with no question", () async {
    final a = await openA();
    await controller.close(a);
    expect(controller.sessions, isEmpty);
    expect(controller.question, isNull);
    expect(emptied, 1);
  });

  test("asks before closing a tab with unsaved changes", () async {
    final a = await openA();
    a.document.code.text = "${a.document.text}// note\n";
    final closing = controller.close(a);
    await pumpEventQueue();
    expect(controller.question?.title, "Save your changes?");
    controller.answer("cancel");
    await closing;
    expect(controller.sessions, [a]);

    final again = controller.close(a);
    await pumpEventQueue();
    controller.answer("save");
    await again;
    expect(backend.saved, hasLength(1));
    expect(controller.sessions, isEmpty);
    expect(emptied, 1);
  });

  test("a tab stays when saving it fails", () async {
    final a = await openA();
    a.document.code.text = "${a.document.text}// note\n";
    backend.saves = false;
    final closing = controller.close(a);
    await pumpEventQueue();
    controller.answer("save");
    await closing;
    expect(controller.sessions, [a]);
  });

  test("drops the changes of a tab on request", () async {
    final a = await openA();
    a.document.code.text = "${a.document.text}// note\n";
    final closing = controller.close(a);
    await pumpEventQueue();
    controller.answer("discard");
    await closing;
    expect(controller.sessions, isEmpty);
    expect(backend.saved, isEmpty);
  });

  test("asks about each unsaved tab when leaving", () async {
    final a = await openA();
    final b = await openA("B");
    await openA("C");
    a.document.code.text = "${a.document.text}// note\n";
    b.document.code.text = "${b.document.text}// note\n";
    expect(controller.hasUnsaved, isTrue);

    final leaving = controller.confirmLeaving();
    await pumpEventQueue();
    expect(controller.active, a);
    controller.answer("save");
    await pumpEventQueue();
    expect(controller.active, b);
    controller.answer("discard");
    expect(await leaving, isTrue);
    expect(backend.saved, hasLength(1));
  });

  test("leaving can be called off", () async {
    final a = await openA();
    a.document.code.text = "${a.document.text}// note\n";
    final leaving = controller.confirmLeaving();
    await pumpEventQueue();
    controller.answer("cancel");
    expect(await leaving, isFalse);
  });

  test("discards a tab with no question", () async {
    final a = await openA();
    a.document.code.text = "${a.document.text}// note\n";
    controller.discard(a);
    expect(controller.sessions, isEmpty);
    expect(controller.question, isNull);
  });

  test("finds the tab of a document", () async {
    await openA();
    final b = await openA("B");
    expect(controller.sessionWhere((d) => d.link == "B"), b);
    expect(controller.sessionWhere((d) => d.link == "Z"), isNull);
  });

  test("opens a dropped preset file in a new tab", () async {
    await openA();
    backend.dropController.add(
      presetFile("dropped.ampvis", FakeBackend.sourceFor("Dropped")),
    );
    await pumpEventQueue();
    expect(controller.sessions, hasLength(2));
    expect(controller.active!.document.stem, "dropped");
    expect(controller.active!.document.label, "dropped.ampvis");
  });

  test("turns away a file that is no preset", () async {
    await controller.dropped(presetFile("notes.txt", "hello"));
    expect(controller.sessions, isEmpty);
    expect(controller.toasts.single.kind, ToastKind.error);
  });

  test("turns away a preset that is too big", () async {
    await controller.openFile(
      StudioFile(
        name: "big.ampvis",
        size: 70 * 1024,
        read: () async => throw StateError("not read"),
      ),
    );
    expect(controller.sessions, isEmpty);
    expect(controller.toasts.single.title, "That file is too big");
  });

  test("says when Amped can't be opened", () async {
    final a = await openA();
    await controller.openInApp(a);
    expect(controller.toasts.last.title, "Amped didn’t open");
  });

  test("tells of a save, and of one that failed", () async {
    final a = await openA();
    expect(await controller.save(a), isTrue);
    expect(controller.toasts.last.kind, ToastKind.success);
    backend.saves = false;
    expect(await controller.save(a), isFalse);
    expect(controller.toasts.last.kind, ToastKind.error);
  });

  test("the error panel quotes the code as it is now", () async {
    final a = await openA();
    const head = "amped-preset 1\nname: A\nauthor: B\n\n";
    a.document.code.text = "${head}slider s &quot;Size&quot; 10..100 = 50\n";
    a.check(showNow: true);
    final first = a.panel;
    expect(first, isNotNull);
    expect(first!.excerpt, contains("&quot;"));

    // Changed, but still not valid, in the same place.
    a.document.code.text = '${head}slider s "Size"; 10..100 = 50\n';
    a.check(showNow: true);
    expect(a.panel, isNotNull);
    expect(a.panel!.excerpt, isNot(contains("&quot;")));
    expect(a.panel!.excerpt, contains('"Size";'));
  });
}

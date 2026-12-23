import "package:amped_vis_studio/amped_vis_studio.dart";
import "package:amped_vis_studio/src/model/toast.dart";
import "package:amped_vis_studio/src/ui/pressable.dart";
import "package:flutter/gestures.dart";
import "package:flutter/services.dart";
import "package:flutter/widgets.dart";
import "package:flutter_test/flutter_test.dart";

import "support.dart";

StudioDocument _doc(String name) => StudioDocument(
  source: FakeBackend.sourceFor(name),
  label: "${name.toLowerCase()}.ampvis",
);

void main() {
  late FakeBackend backend;
  late StudioController controller;

  Future<void> start(
    WidgetTester tester, {
    FakeBackend? with_,
    StudioFeatures features = const StudioFeatures(
      tabs: true,
      openInApp: true,
    ),
  }) async {
    backend = with_ ?? FakeBackend(features_: features, initial: _doc("Alpha"));
    controller = StudioController(backend: backend);
    addTearDown(controller.dispose);
    await pumpStudio(tester, controller);
  }

  studioTest("the Open in Amped picture fits its button", (tester) async {
    await start(tester);
    final logo = find.byWidgetPredicate(
      (w) =>
          w is Image &&
          w.image is AssetImage &&
          (w.image as AssetImage).assetName == "assets/amped-logo.png",
    );
    final picture = find.ancestor(of: logo, matching: find.byType(SizedBox));
    expect(tester.getSize(picture.first), const Size.square(18));
  });

  group("toasts", () {
    studioTest("saving says so, and the toast leaves by itself", (
      tester,
    ) async {
      await start(tester);
      await tapLabel(tester, "Save in this browser");
      expect(find.text("Saved"), findsOneWidget);
      expect(find.text("Saved."), findsOneWidget);
      await tester.pump(const Duration(seconds: 3));
      expect(find.text("Saved"), findsOneWidget);
      await tester.pump(const Duration(seconds: 3));
      await settle(tester);
      expect(find.text("Saved"), findsNothing);
      expect(controller.toasts, isEmpty);
    });

    studioTest("the close button dismisses a toast", (tester) async {
      await start(tester);
      controller.toast(ToastKind.error, "Oops", "Something broke.");
      controller.toast(ToastKind.warning, "Careful", "");
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text("Oops"), findsOneWidget);
      expect(find.text("Careful"), findsOneWidget);
      await tester.tap(
        find
            .byWidgetPredicate(
              (w) => w is Pressable && w.semanticLabel == "Close",
            )
            .first,
      );
      await settle(tester);
      expect(find.text("Oops"), findsNothing);
      expect(find.text("Careful"), findsOneWidget);
    });

    studioTest("pointing at a toast holds it", (tester) async {
      await start(tester);
      controller.toast(ToastKind.info, "Held", "Stays.");
      await tester.pump(const Duration(milliseconds: 400));
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: Offset.zero);
      addTearDown(mouse.removePointer);
      await mouse.moveTo(tester.getCenter(find.text("Held")));
      await tester.pump(const Duration(seconds: 10));
      expect(find.text("Held"), findsOneWidget);
    });

    studioTest(
      "a toast dragged far enough away goes, a short drag comes back",
      (
        tester,
      ) async {
        await start(tester);
        controller.toast(ToastKind.success, "Swipe", "Away.");
        await tester.pump(const Duration(milliseconds: 400));
        await tester.drag(find.text("Swipe"), const Offset(30, 0));
        await tester.pump(const Duration(milliseconds: 100));
        expect(find.text("Swipe"), findsOneWidget);
        await tester.drag(find.text("Swipe"), const Offset(200, 0));
        await settle(tester);
        expect(find.text("Swipe"), findsNothing);
        expect(controller.toasts, isEmpty);
      },
    );
  });

  group("questions and notes", () {
    studioTest("a question's buttons answer it", (tester) async {
      await start(tester);
      final answer = controller.ask(
        const StudioQuestion(
          title: "Sure?",
          body: "Really.",
          choices: [
            StudioChoice("yes", "Yes"),
            StudioChoice("no", "No", focused: true),
          ],
        ),
      );
      await tester.pump();
      expect(find.text("Sure?"), findsOneWidget);
      expect(find.text("Really."), findsOneWidget);
      await tester.tap(find.text("Yes"));
      expect(await answer, "yes");
      await tester.pump();
      expect(find.text("Sure?"), findsNothing);
    });

    studioTest("escape cancels a question", (tester) async {
      await start(tester);
      final answer = controller.ask(
        const StudioQuestion(
          title: "Sure?",
          body: "Really.",
          choices: [StudioChoice("yes", "Yes", focused: true)],
        ),
      );
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      expect(await answer.timeout(const Duration(seconds: 5)), "cancel");
    });

    studioTest("dragging a file over the window shows where to drop", (
      tester,
    ) async {
      await start(tester);
      backend.draggingController.add(true);
      await tester.pump();
      expect(find.text("Drop to open"), findsOneWidget);
      expect(find.textContaining(".ampvis"), findsWidgets);
      backend.draggingController.add(false);
      await tester.pump();
      expect(find.text("Drop to open"), findsNothing);
    });

    studioTest("a draft changed elsewhere offers both versions", (
      tester,
    ) async {
      await start(tester);
      backend.elsewhereController.add(null);
      await tester.pump();
      expect(find.textContaining("changed in another tab"), findsOneWidget);
      await tester.tap(find.text("Load the other one"));
      await tester.pump();
      expect(backend.lastKeepMine, isFalse);
      expect(find.textContaining("changed in another tab"), findsNothing);
    });

    studioTest("work that isn't kept is warned of after a save", (
      tester,
    ) async {
      await start(tester, with_: _Unkept());
      await tapLabel(tester, "Save in this browser");
      expect(find.textContaining("isn’t keeping your work"), findsOneWidget);
    });
  });

  group("the document's toolbar", () {
    studioTest("word wrap, download and the app", (tester) async {
      await start(tester);
      await tester.tapAt(
        tester.getTopLeft(find.text("Word wrap")) + const Offset(2, 2),
      );
      await tester.pump();
      expect(backend.wrap, isTrue);
      await tester.tapAt(
        tester.getTopLeft(find.text("Word wrap")) + const Offset(2, 2),
      );
      await tester.pump();
      expect(backend.wrap, isFalse);

      await tapLabel(tester, "Download");
      expect(backend.events, contains("download alpha.ampvis"));

      await tapLabel(tester, "Open in Amped");
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text("Amped didn’t open"), findsOneWidget);
    });

    studioTest("format and undo work on the code", (tester) async {
      await start(tester);
      final code = controller.active!.document.code;
      code.text = "amped-preset 1\nname:   Alpha\n\n[shape s]\npoints:   4\n";
      await tester.pump(const Duration(milliseconds: 400));
      await tapLabel(tester, "Format");
      expect(code.text, contains("name: Alpha"));
      expect(find.text("Formatted"), findsOneWidget);
    });

    studioTest("a file is opened in another tab", (tester) async {
      await start(tester);
      backend.pickedPreset = presetFile(
        "mine.ampvis",
        FakeBackend.sourceFor("Mine"),
      );
      await tapLabel(tester, "Open file…");
      await tester.pump(const Duration(milliseconds: 100));
      expect(controller.sessions, hasLength(2));
      expect(find.text("Mine"), findsWidgets);
    });

    studioTest("the reference opens, and escape closes it", (tester) async {
      await start(tester);
      await tapLabel(tester, "Language reference");
      await tester.pump(const Duration(milliseconds: 500));
      expect(controller.referenceOpen, isTrue);
      expect(find.text("Reference"), findsWidgets);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pump(const Duration(milliseconds: 500));
      expect(controller.referenceOpen, isFalse);
    });

    studioTest("expanding fills the window, and collapsing gives it back", (
      tester,
    ) async {
      await start(tester);
      await tapLabel(tester, "Expand");
      for (var i = 0; i < 30; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }
      expect(controller.expanded, isTrue);
      await tapLabel(tester, "Collapse");
      for (var i = 0; i < 40; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }
      expect(controller.expanded, isFalse);
    });

    studioTest("the file can be renamed", (tester) async {
      await start(tester);
      await tapLabel(tester, "Rename the file");
      await tester.pump(const Duration(milliseconds: 100));
      final field = find.byWidgetPredicate(
        (w) => w is EditableText && w.controller.text == "alpha",
      );
      expect(field, findsOneWidget);
      await tester.enterText(field, "beta");
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pump();
      expect(controller.active!.document.label, "beta.ampvis");
    });

    studioTest("saving with the keyboard", (tester) async {
      await start(tester);
      await tester.sendKeyDownEvent(LogicalKeyboardKey.control);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyS);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.control);
      await tester.pump();
      expect(backend.saved, hasLength(1));
    });
  });

  group("tabs", () {
    studioTest("closing a tab with changes asks, and Don't save closes it", (
      tester,
    ) async {
      await start(tester);
      controller.active!.document.code.text += "\n# more\n";
      await tester.pump();
      await tapLabel(tester, "Close the tab");
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.text("Save your changes?"), findsOneWidget);
      await tester.tap(find.text("Don’t save"));
      await tester.pump(const Duration(milliseconds: 200));
      expect(controller.sessions, isEmpty);
    });

    studioTest("tabs are switched by tapping them", (tester) async {
      await start(tester);
      await controller.openPreset(
        const StudioPresetItem(id: "b", name: "Beta"),
      );
      await tester.pump(const Duration(milliseconds: 100));
      expect(controller.activeIndex, 1);
      await tester.tap(find.text("Alpha").first);
      await tester.pump(const Duration(milliseconds: 100));
      expect(controller.activeIndex, 0);
    });
  });
}

class _Unkept extends FakeBackend {
  _Unkept()
    : super(
        features_: const StudioFeatures(tabs: true),
        initial: StudioDocument(
          source: FakeBackend.sourceFor("Alpha"),
          label: "alpha.ampvis",
        ),
      );

  @override
  bool get keepsWork => false;
}

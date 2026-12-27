import "package:amped_vis_studio/amped_vis_studio.dart";
import "package:amped_vis_studio/src/panels/preview_pane.dart";
import "package:amped_vis_studio/src/reference/reference_view.dart";
import "package:flutter/foundation.dart";
import "package:flutter/gestures.dart";
import "package:flutter/widgets.dart";
import "package:flutter_test/flutter_test.dart";

import "support.dart";

void main() {
  testWidgets("shows a tab for each preset, titled by its name", (
    tester,
  ) async {
    tester.view
      ..physicalSize = const Size(1200, 800)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final controller = StudioController(backend: FakeBackend());
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: MediaQuery(
          data: const MediaQueryData(size: Size(1200, 800)),
          child: StudioFlow(controller: controller),
        ),
      ),
    );
    await controller.openPreset(const StudioPresetItem(id: "a", name: "Alpha"));
    await controller.openPreset(const StudioPresetItem(id: "b", name: "Beta"));
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.text("Alpha"), findsWidgets);
    expect(find.text("Beta"), findsWidgets);
    expect(tester.takeException(), isNull);

    // The tab follows the name in the code until the file is renamed.
    final document = controller.active!.document;
    document.code.text = document.text.replaceFirst(
      "name: Beta",
      "name: Delta",
    );
    await tester.pump();
    expect(find.text("Delta"), findsWidgets);
    document.rename("gamma");
    await tester.pump();
    expect(find.text("Delta"), findsNothing);
    expect(find.text("gamma"), findsWidgets);

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets("morphs into the expanded layout and back", (tester) async {
    tester.view
      ..physicalSize = const Size(1300, 800)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final controller = StudioController(backend: FakeBackend());
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: MediaQuery(
          data: const MediaQueryData(size: Size(1300, 800)),
          child: StudioFlow(controller: controller),
        ),
      ),
    );
    await controller.openPreset(const StudioPresetItem(id: "a", name: "Alpha"));
    await tester.pump(const Duration(milliseconds: 100));

    final before = tester.getTopLeft(find.byType(PreviewPane));
    final toggled = controller.toggleExpanded();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    // The preview travels: it is neither where it was nor where it ends up.
    final during = tester.getTopLeft(find.byType(PreviewPane));
    for (var i = 0; i < 30; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    await toggled;
    final after = tester.getTopLeft(find.byType(PreviewPane));
    expect(after, isNot(before));
    expect(during, isNot(after));
    expect(controller.expanded, isTrue);
    expect(controller.drawerOpen, isFalse);
    expect(tester.takeException(), isNull);

    // The divider between the editor and the preview moves them.
    final share = controller.editorShare;
    final grip = find.bySemanticsLabel("Resize the editor and the preview");
    expect(grip, findsOneWidget);
    await tester.drag(grip, const Offset(120, 0));
    await tester.pump();
    expect(controller.editorShare, greaterThan(share));

    final back = controller.toggleExpanded();
    for (var i = 0; i < 30; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    await back;
    expect(controller.expanded, isFalse);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets("the reference's text can be selected", (tester) async {
    tester.view
      ..physicalSize = const Size(1200, 800)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final controller = StudioController(backend: FakeBackend());
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: MediaQuery(
          data: const MediaQueryData(size: Size(1200, 800)),
          child: StudioFlow(controller: controller),
        ),
      ),
    );
    controller.setReference(open: true);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text("Reference"), findsWidgets);
    await tester.tap(find.text("Reference").last);
    await tester.pump();
    expect(find.byType(SelectableRegion), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets("code in the reference shows as it was written", (tester) async {
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: MediaQuery(
          data: const MediaQueryData(),
          child: Overlay.wrap(
            child: ReferenceView(
              markdown:
                  '# Code\n\nUse `a < b & "c"` here.\n\n```\n'
                  'slider ring "Ring size" 10..100 = 50\n'
                  "x = a < b && c > d\n```\n",
              onLink: (_) {},
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text("Code"));
    await tester.pumpAndSettle();
    expect(
      find.textContaining(
        'slider ring "Ring size" 10..100',
        findRichText: true,
      ),
      findsOneWidget,
    );
    expect(
      find.textContaining("x = a < b && c > d", findRichText: true),
      findsOneWidget,
    );
    expect(
      find.textContaining('a < b & "c"', findRichText: true),
      findsOneWidget,
    );
    expect(find.textContaining("&quot;", findRichText: true), findsNothing);
  });

  testWidgets("text in the editor can be selected with the pointer", (
    tester,
  ) async {
    tester.view
      ..physicalSize = const Size(1300, 800)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final controller = StudioController(backend: FakeBackend());
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: MediaQuery(
          data: const MediaQueryData(size: Size(1300, 800)),
          child: StudioFlow(controller: controller),
        ),
      ),
    );
    await controller.openPreset(const StudioPresetItem(id: "a", name: "Alpha"));
    await tester.pump(const Duration(milliseconds: 100));
    final code = controller.active!.document.code;

    final box = find.byWidgetPredicate(
      (w) => w is EditableText && w.controller == code,
    );
    final at = tester.getTopLeft(box) + const Offset(2, 8);
    // Dragged across.
    final gesture = await tester.startGesture(
      at,
      kind: PointerDeviceKind.mouse,
    );
    await gesture.moveBy(const Offset(120, 0));
    await gesture.up();
    await tester.pump();
    expect(code.selection.isCollapsed, isFalse);

    // Double-clicked: a word.
    await tester.tapAt(at + const Offset(20, 0));
    await tester.pump(const Duration(milliseconds: 50));
    await tester.tapAt(at + const Offset(20, 0));
    await tester.pump();
    expect(code.selection.isCollapsed, isFalse);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets("a right click in the editor offers cut, copy and paste", (
    tester,
  ) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    tester.view
      ..physicalSize = const Size(1300, 800)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final controller = StudioController(backend: FakeBackend());
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: MediaQuery(
          data: const MediaQueryData(size: Size(1300, 800)),
          child: StudioFlow(controller: controller),
        ),
      ),
    );
    await controller.openPreset(const StudioPresetItem(id: "a", name: "Alpha"));
    await tester.pump(const Duration(milliseconds: 100));
    final code = controller.active!.document.code;
    final box = find.byWidgetPredicate(
      (w) => w is EditableText && w.controller == code,
    );
    final at = tester.getTopLeft(box) + const Offset(20, 8);
    final gesture = await tester.startGesture(
      at,
      kind: PointerDeviceKind.mouse,
    );
    await gesture.moveBy(const Offset(80, 0));
    await gesture.up();
    await tester.pump();

    await tester.tapAt(
      at + const Offset(10, 0),
      buttons: kSecondaryButton,
      kind: PointerDeviceKind.mouse,
    );
    await tester.pump();
    expect(find.text("Copy"), findsOneWidget);
    expect(find.text("Cut"), findsOneWidget);
    expect(find.text("Select all"), findsOneWidget);
    expect(find.text("Paste"), findsOneWidget);
    // With text selected, cut and copy work.
    expect(
      tester
          .widget<Opacity>(
            find
                .ancestor(of: find.text("Copy"), matching: find.byType(Opacity))
                .first,
          )
          .opacity,
      1,
    );

    // With nothing selected, they don't.
    await tester.tapAt(
      at + const Offset(0, 400),
      kind: PointerDeviceKind.mouse,
    );
    await tester.pump(const Duration(milliseconds: 400));
    code.selection = const TextSelection.collapsed(offset: 3);
    tester.state<EditableTextState>(box).showToolbar();
    await tester.pump();
    expect(find.text("Copy"), findsOneWidget);
    expect(
      tester
          .widget<Opacity>(
            find
                .ancestor(of: find.text("Copy"), matching: find.byType(Opacity))
                .first,
          )
          .opacity,
      lessThan(1),
    );
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets("an emptied editor takes a right click anywhere in it", (
    tester,
  ) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    tester.view
      ..physicalSize = const Size(1300, 800)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final controller = StudioController(backend: FakeBackend());
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: MediaQuery(
          data: const MediaQueryData(size: Size(1300, 800)),
          child: StudioFlow(controller: controller),
        ),
      ),
    );
    await controller.openPreset(const StudioPresetItem(id: "a", name: "Alpha"));
    await tester.pump(const Duration(milliseconds: 100));
    final code = controller.active!.document.code;
    code.text = "";
    await tester.pump(const Duration(milliseconds: 100));
    final box = find.byWidgetPredicate(
      (w) => w is EditableText && w.controller == code,
    );
    final top = tester.getTopLeft(box);
    await tester.tapAt(
      Offset(top.dx + 200, top.dy + 400),
      buttons: kSecondaryButton,
      kind: PointerDeviceKind.mouse,
    );
    await tester.pump();
    expect(find.text("Paste"), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });
}

import "package:amped_vis_studio/amped_vis_studio.dart";
import "package:flutter/gestures.dart";
import "package:flutter/services.dart";
import "package:flutter_test/flutter_test.dart";

import "support.dart";

void main() {
  studioTest("pointing at a tool button and tabbing through them", (
    tester,
  ) async {
    final backend = FakeBackend(
      features_: const StudioFeatures(tabs: true, openInApp: true),
      initial: StudioDocument(source: controlsPreset, label: "c.ampvis"),
    );
    final controller = StudioController(backend: backend);
    addTearDown(controller.dispose);
    await pumpStudio(tester, controller);

    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: Offset.zero);
    addTearDown(mouse.removePointer);
    for (final label in ["Pause", "Restart", "Fullscreen", "Undo", "Format"]) {
      final button = find.bySemanticsLabel(label);
      expect(button, findsWidgets, reason: label);
      await mouse.moveTo(tester.getCenter(button.first));
      await settle(tester, const Duration(milliseconds: 400));
      await mouse.down(tester.getCenter(button.first));
      await tester.pump(const Duration(milliseconds: 50));
      await mouse.up();
      await settle(tester, const Duration(milliseconds: 300));
      await mouse.moveTo(Offset.zero);
      await settle(tester, const Duration(milliseconds: 300));
    }

    for (var i = 0; i < 12; i++) {
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump(const Duration(milliseconds: 50));
    }
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await settle(tester, const Duration(milliseconds: 400));
  });
}

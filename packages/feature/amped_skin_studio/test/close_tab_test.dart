import "package:amped_skin_studio/amped_skin_studio.dart";
import "package:flutter/services.dart";
import "package:flutter_test/flutter_test.dart";

import "code_field.dart";
import "support.dart";

const _path = "scripts/main.m";

void main() {
  for (final command in [
    LogicalKeyboardKey.controlLeft,
    LogicalKeyboardKey.metaLeft,
  ]) {
    testWidgets("${command.keyLabel}+W on an edited file asks, and Don't save "
        "loses the edit", (tester) async {
      final c = SkinStudioController(sampleProject());
      addTearDown(c.dispose);
      await pumpStudio(tester, c, FakeHost());
      c.open(_path);
      await tester.pumpAndSettle();
      final saved = c.textOf(_path);
      await tester.enterText(codeField, "// changed");
      await tester.pumpAndSettle();

      await tester.sendKeyDownEvent(command);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyW);
      await tester.sendKeyUpEvent(command);
      await tester.pumpAndSettle();
      expect(c.openPaths, contains(_path));

      await tester.tap(find.text("Don’t save"));
      await tester.pumpAndSettle();
      expect(c.openPaths, isNot(contains(_path)));
      expect(c.textOf(_path), saved);
      expect(c.isDirty(_path), isFalse);
    });
  }
}

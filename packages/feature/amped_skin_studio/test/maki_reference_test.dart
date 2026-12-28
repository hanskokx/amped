import "package:amped_skin_studio/amped_skin_studio.dart";
import "package:flutter/services.dart";
import "package:flutter_test/flutter_test.dart";

import "code_field.dart";
import "skin_colors_editor_test.dart" show openText, shown;

const _script =
    "#include <lib/std.mi>\n"
    "Global Timer ticker;\n"
    "System.onScriptLoaded() {\n"
    "  ticker.setDelay(1000);\n"
    "  int len = getPlayItemLength();\n"
    "}\n";

void main() {
  for (final (word, title) in [
    ("setDelay", "Timer"),
    ("getPlayItemLength", "System"),
    ("Timer", "Timer"),
  ]) {
    testWidgets("going to $word, which the scripts don't declare, opens the "
        "reference at $title", (tester) async {
      final c = await openText(tester, "scripts/a.m", _script);
      await tester.tap(codeField);
      shown(tester).selection = TextSelection.collapsed(
        offset: _script.indexOf(word) + 2,
      );
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.f12);
      await tester.pumpAndSettle();
      expect(c.activePath, StudioPanel.reference.tabId);
      expect(find.text(title, findRichText: true), findsWidgets);
      expect(find.text("All classes"), findsOneWidget);
    });
  }
}

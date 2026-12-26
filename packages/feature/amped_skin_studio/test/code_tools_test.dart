import "package:amped_platform_ui/amped_platform_ui.dart";
import "package:amped_shared_ui/design.dart";
import "package:amped_skin_studio/amped_skin_studio.dart";
import "package:amped_skin_studio/src/panels/quick_open.dart";
import "package:flutter/services.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";

import "code_field.dart";
import "support.dart";

const _script = """
#include <lib/std.mi>
#include "shared.mi"
Global Button play;
System.onScriptLoaded() {
  play = getScriptGroup().findObject("play");
  shared = 1;
}
""";

const _shared = "Global int shared;\n";

SkinStudioController _controller() {
  final project = sampleProject(script: _script)
    ..files.writeText("scripts/shared.mi", _shared)
    ..files.writeText(
      "scripts/other.m",
      '#include "shared.mi"\nSystem.onPlay() { shared = 2; }\n',
    );
  return SkinStudioController(project);
}

Future<SkinStudioController> _open(WidgetTester tester) async {
  final c = _controller();
  addTearDown(c.dispose);
  await pumpStudio(tester, c, FakeHost());
  c.open("scripts/main.m");
  await tester.pumpAndSettle();
  // The studio's shortcuts answer while the focus is inside it.
  await tester.tap(_editor);
  await tester.pumpAndSettle();
  return c;
}

Future<void> _chord(
  WidgetTester tester,
  LogicalKeyboardKey key, {
  bool shift = false,
}) async {
  await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
  if (shift) await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
  await tester.sendKeyEvent(key);
  if (shift) await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
  await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
  await tester.pumpAndSettle();
}

Future<void> _command(WidgetTester tester, String name) async {
  await tester.tap(find.byTooltip("Commands"));
  await tester.pumpAndSettle();
  await tester.enterText(
    find.widgetWithText(TextField, "Type a command"),
    name,
  );
  await tester.pumpAndSettle();
  // The dock's buttons have labels too, so look only in the list.
  await tester.tap(find.widgetWithText(PlatformInkWell, name).last);
  await tester.pumpAndSettle();
}

// The editor's field, the only one while no picker or find bar is open.
Finder get _editor => codeField;

TextEditingController _text(WidgetTester tester) =>
    tester.widget<EditableText>(_editor).controller;

Future<void> _caretAt(WidgetTester tester, String needle, int plus) async {
  await tester.tap(_editor);
  await tester.pump();
  _text(tester).selection = TextSelection.collapsed(
    offset: _text(tester).text.indexOf(needle) + plus,
  );
  await tester.pump();
}

void main() {
  test("matching ranks a hit in the name first", () {
    expect(matchingFiles(["a/b.m", "b/a.m"], "a"), ["b/a.m", "a/b.m"]);
    expect(matchingFiles(["a/b.m"], "zz"), isEmpty);
  });

  test("references are found across the scripts that see a name", () {
    final c = _controller();
    addTearDown(c.dispose);
    expect(c.references, isNull);
    c.findReferences("scripts/main.m", _script.indexOf("shared = 1"));
    expect(
      [for (final r in c.references!) (r.path, r.line, r.text)],
      [
        ("scripts/main.m", 6, "shared = 1;"),
        ("scripts/other.m", 2, "System.onPlay() { shared = 2; }"),
        ("scripts/shared.mi", 1, "Global int shared;"),
      ],
    );
    c.findReferences("scripts/main.m", 0);
    expect(c.references, isEmpty);
    c.closeReferences();
    expect(c.references, isNull);
  });

  testWidgets("typing a call shows its parameters; Escape puts them away", (
    tester,
  ) async {
    await _open(tester);
    await tester.tap(_editor);
    const call = "  setVolume(";
    final typed = _script.replaceFirst("  shared = 1;", call);
    await tester.enterText(_editor, typed);
    _text(tester).selection = TextSelection.collapsed(
      offset: typed.indexOf(call) + call.length,
    );
    await tester.pumpAndSettle();
    await _chord(tester, LogicalKeyboardKey.space, shift: true);
    final hint = find.textContaining(
      "System.setVolume(int)",
      findRichText: true,
    );
    expect(hint, findsOneWidget);
    expect(find.text("Sets the volume, from 0 to 255."), findsOneWidget);
    // Leaving the call takes the hint with it.
    _text(tester).selection = const TextSelection.collapsed(offset: 0);
    await tester.pumpAndSettle();
    expect(hint, findsNothing);
  });

  testWidgets("Shift+F12 lists references, and a tap goes to one", (
    tester,
  ) async {
    final c = await _open(tester);
    await _caretAt(tester, "shared = 1", 1);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.f12);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
    await tester.pumpAndSettle();
    expect(find.text("3 references"), findsOneWidget);
    await tester.tap(find.textContaining("Global int shared;"));
    await tester.pumpAndSettle();
    expect(c.activePath, "scripts/shared.mi");
    await tester.tap(find.byTooltip("Close references"));
    await tester.pumpAndSettle();
    expect(find.text("3 references"), findsNothing);
  });

  testWidgets("the outline lists declarations and goes to one", (tester) async {
    final c = await _open(tester);
    await _chord(tester, LogicalKeyboardKey.keyO, shift: true);
    expect(find.text("System.onScriptLoaded"), findsOneWidget);
    await tester.tap(find.text("play").last);
    await tester.pumpAndSettle();
    expect((c.reveal!.line, c.reveal!.path), (3, "scripts/main.m"));
    c.open("notes.txt");
    await tester.pumpAndSettle();
    // Only a script has an outline.
    expect(find.text("System.onScriptLoaded"), findsNothing);
  });

  testWidgets("the palette runs commands, the editor's among them", (
    tester,
  ) async {
    final c = await _open(tester);
    await _command(tester, "Outline");
    expect(find.text("System.onScriptLoaded"), findsOneWidget);
    await _command(tester, "Find");
    expect(find.byType(AmpedTextField), findsNWidgets(2));
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    await _caretAt(tester, "Global Button", 0);
    await _command(tester, "Toggle comment");
    expect(c.textOf("scripts/main.m"), contains("// Global Button"));
    for (final name in [
      "Go to definition",
      "Find references",
      "Parameter hints",
      "Cursors",
      "Debugger",
      "Reference",
      "Show the code or the picture",
    ]) {
      await tester.tap(find.byTooltip("Commands"));
      await tester.pumpAndSettle();
      final field = find.widgetWithText(TextField, "Type a command");
      await tester.enterText(field, name);
      await tester.pumpAndSettle();
      if (find.text(name).evaluate().isNotEmpty) {
        await tester.testTextInput.receiveAction(TextInputAction.done);
      }
      await tester.pumpAndSettle();
    }
  });

  testWidgets("Ctrl+T goes to a name declared in any script", (tester) async {
    final c = await _open(tester);
    await _chord(tester, LogicalKeyboardKey.keyT);
    await tester.enterText(
      find.widgetWithText(TextField, "Go to symbol"),
      "onPlay",
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text("System.onPlay"));
    await tester.pumpAndSettle();
    expect(c.activePath, "scripts/other.m");
  });
}

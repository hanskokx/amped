import "package:amped_skin_studio/amped_skin_studio.dart";
import "package:flutter/gestures.dart";
import "package:flutter/rendering.dart";
import "package:flutter/services.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";

import "code_field.dart";
import "support.dart";

const _xml = '<include file="player-normal.xml"/>\n';

Future<SkinStudioController> _open(WidgetTester tester) async {
  final c = SkinStudioController(
    sampleProject()
      ..files.writeText("links.xml", _xml)
      ..files.writeText("player-normal.xml", "<elements/>\n"),
  );
  addTearDown(c.dispose);
  await pumpStudio(tester, c, FakeHost());
  c.open("links.xml");
  await tester.pumpAndSettle();
  return c;
}

// Where the first letter of [word] is on screen.
Offset _over(WidgetTester tester, String word) {
  final editable = tester
      .state<EditableTextState>(find.byType(EditableText))
      .renderEditable;
  final caret = editable.getLocalRectForCaret(
    TextPosition(offset: _xml.indexOf(word) + 1),
  );
  return editable.localToGlobal(caret.center);
}

// The text shown underlined, or null.
String? _underlined(WidgetTester tester) {
  final span = tester
      .state<EditableTextState>(find.byType(EditableText))
      .renderEditable
      .text!;
  final out = StringBuffer();
  span.visitChildren((child) {
    if (child is TextSpan &&
        child.style?.decoration == TextDecoration.underline) {
      out.write(child.text);
    }
    return true;
  });
  return out.isEmpty ? null : "$out";
}

MouseCursor? _cursor() =>
    RendererBinding.instance.mouseTracker.debugDeviceActiveCursor(1);

// Clicks the middle of the include's file name, with [key] held.
Future<void> _click(WidgetTester tester, LogicalKeyboardKey key) async {
  await tester.sendKeyDownEvent(key);
  await tester.tapAt(_over(tester, "normal"), kind: PointerDeviceKind.mouse);
  await tester.sendKeyUpEvent(key);
  await tester.pumpAndSettle();
}

void main() {
  for (final key in [
    LogicalKeyboardKey.controlLeft,
    LogicalKeyboardKey.metaLeft,
  ]) {
    testWidgets("${key.keyLabel} click opens the file", (tester) async {
      final c = await _open(tester);
      await _click(tester, key);
      expect(c.activePath, "player-normal.xml");
      expect(c.openPaths, contains("links.xml"));
    });
  }

  testWidgets("an Alt click still only adds a caret", (tester) async {
    final c = await _open(tester);
    await _click(tester, LogicalKeyboardKey.altLeft);
    expect(c.activePath, "links.xml");
  });

  for (final (name, key) in [
    ("Cmd", LogicalKeyboardKey.metaLeft),
    ("Ctrl", LogicalKeyboardKey.controlLeft),
  ]) {
    testWidgets("$name over a link underlines it, with a hand", (tester) async {
      await _open(tester);
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: Offset.zero);
      addTearDown(mouse.removePointer);
      await mouse.moveTo(_over(tester, "normal"));
      await tester.pump();
      expect(_underlined(tester), isNull);

      // The pointer is still: the key alone shows the link.
      await tester.sendKeyDownEvent(key);
      await tester.pump();
      expect(_underlined(tester), "player-normal.xml");
      expect(_cursor(), SystemMouseCursors.click);

      await mouse.moveTo(_over(tester, "include"));
      await tester.pump();
      expect(_underlined(tester), isNull);
      expect(_cursor(), SystemMouseCursors.text);

      await mouse.moveTo(_over(tester, "normal"));
      await tester.sendKeyUpEvent(key);
      await tester.pump();
      expect(_underlined(tester), isNull);
      expect(_cursor(), SystemMouseCursors.text);
    });
  }

  testWidgets("a link's card shows what it leads to", (tester) async {
    await _open(tester);
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: Offset.zero);
    addTearDown(mouse.removePointer);
    final name = find.text("player-normal.xml");
    final before = name.evaluate().length;
    await mouse.moveTo(_over(tester, "normal"));
    await tester.pump();
    // The card's last line says which file the link opens.
    expect(name, findsNWidgets(before + 1));
  });

  testWidgets("F12 follows the link at the caret", (tester) async {
    final c = await _open(tester);
    tester
        .widget<EditableText>(find.byType(EditableText))
        .controller
        .selection = TextSelection.collapsed(
      offset: _xml.indexOf("normal"),
    );
    tester
        .widget<EditableText>(find.byType(EditableText))
        .focusNode
        .requestFocus();
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.f12);
    await tester.pumpAndSettle();
    expect(c.activePath, "player-normal.xml");
  });
}

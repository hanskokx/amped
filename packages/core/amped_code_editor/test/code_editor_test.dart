import "dart:math" as math;

import "package:amped_code_editor/amped_code_editor.dart";
import "package:amped_shared_ui/design.dart";
import "package:amped_theme/amped_theme.dart";
import "package:flutter/gestures.dart";
import "package:flutter/services.dart";
import "package:flutter/widgets.dart";
import "package:flutter_test/flutter_test.dart";

import "support.dart";

final CodeEditorStrings _strings = CodeEditorStrings(
  editor: "Code",
  find: "Find",
  replaceWith: "Replace with",
  noMatches: "No matches",
  matchCount: (current, count) => "$current of $count",
  matchCase: "Match case",
  previousMatch: "Previous",
  nextMatch: "Next",
  replace: "Replace",
  replaceAll: "Replace all",
  close: "Close",
  goToLine: "Go to line",
  fold: "Fold",
  unfold: "Unfold",
  suggestions: "Suggestions",
  parameterHints: "Parameter hints",
  cut: "Cut",
  copy: "Copy",
  paste: "Paste",
  selectAll: "Select all",
);

Future<void> _pump(WidgetTester tester, Widget editor) async {
  await tester.pumpWidget(
    WidgetsApp(
      color: const Color(0xFF000000),
      pageRouteBuilder: <T>(settings, builder) => PageRouteBuilder<T>(
        settings: settings,
        pageBuilder: (context, _, _) => builder(context),
      ),
      home: editor,
    ),
  );
  await tester.pump();
}

void main() {
  testWidgets("the editor sets its code in the font chosen", (tester) async {
    final controller = CodeController(
      text: "int a;",
      language: CodeLanguage.maki,
    );
    addTearDown(controller.dispose);
    await _pump(
      tester,
      EditorFontScope(
        font: const EditorFont(family: "Menlo", size: 18),
        child: CodeEditor(controller: controller, strings: _strings),
      ),
    );
    final style = tester.widget<EditableText>(find.byType(EditableText)).style;
    expect(style.fontFamily, "Menlo");
    expect(style.fontSize, 18);
  });

  testWidgets("scrolling during an Alt drag keeps the box's start", (
    tester,
  ) async {
    final controller = CodeController(
      text: [for (var i = 0; i < 200; i++) "line $i of the text"].join("\n"),
    );
    addTearDown(controller.dispose);
    await _pump(
      tester,
      CodeEditor(controller: controller, strings: _strings),
    );
    final editable = tester
        .state<EditableTextState>(find.byType(EditableText))
        .renderEditable;
    Offset at(int offset) => editable.localToGlobal(
      editable.getLocalRectForCaret(TextPosition(offset: offset)).center,
    );
    int lineOf(int offset) =>
        "\n".allMatches(controller.text.substring(0, offset)).length;

    final from = at(controller.offsetAt(3, 1)!);
    final to = at(controller.offsetAt(6, 5)!);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.altLeft);
    final drag = await tester.startGesture(from, kind: PointerDeviceKind.mouse);
    await drag.moveTo(to);
    await tester.pump();
    final last = lineOf(controller.selection.extentOffset);

    // The wheel or trackpad, while the button is held and the mouse is still.
    final scroll = tester
        .widgetList<SingleChildScrollView>(find.byType(SingleChildScrollView))
        .firstWhere((s) => s.scrollDirection == Axis.vertical)
        .controller!;
    scroll.jumpTo(100);
    await tester.pump();

    final layer = tester.widget<CodeCaretLayer>(find.byType(CodeCaretLayer));
    final rows = [for (final s in layer.carets.all) lineOf(s.start)]..sort();
    expect(rows.first, 2, reason: "the box still starts where it did");
    expect(rows.last, greaterThan(last), reason: "and reaches further");

    // Moving the mouse afterwards keeps the start too.
    await drag.moveBy(const Offset(1, 0));
    await tester.pump();
    expect(
      layer.carets.all.map((s) => lineOf(s.start)).reduce(math.min),
      2,
    );

    await drag.up();
    await tester.sendKeyUpEvent(LogicalKeyboardKey.altLeft);
    // Once let go, scrolling leaves the carets alone.
    final kept = layer.carets.all;
    scroll.jumpTo(200);
    await tester.pump();
    expect(layer.carets.all, kept);
  });

  testWidgets("wrapped lines push the next numbers down", (tester) async {
    final controller = CodeController(text: "${"word " * 80}\nb");
    addTearDown(controller.dispose);
    final key = GlobalKey<CodeEditorState>();
    Future<double> second({required bool wrap}) async {
      await _pump(
        tester,
        CodeEditor(
          key: key,
          controller: controller,
          strings: _strings,
          wrap: wrap,
          errorLine: 2,
        ),
      );
      return tester.widget<CodeGutter>(find.byType(CodeGutter)).layout.top(1);
    }

    final straight = await second(wrap: false);
    expect(await second(wrap: true), greaterThan(straight * 2));
  });

  testWidgets("a right click offers the clipboard", (tester) async {
    final controller = CodeController(text: "abc");
    addTearDown(controller.dispose);
    await _pump(
      tester,
      CodeEditor(controller: controller, strings: _strings),
    );
    await tester.tapAt(
      tester.getTopLeft(find.byType(EditableText)) + const Offset(5, 5),
      buttons: kSecondaryButton,
      kind: PointerDeviceKind.mouse,
    );
    await tester.pumpAndSettle();
    expect(find.text("Select all"), findsOneWidget);
    await tester.tap(find.text("Select all"));
    await tester.pumpAndSettle();
    expect(controller.selection.textInside(controller.text), "abc");
  });

  testWidgets("Tab indents, and after Escape leaves the editor", (
    tester,
  ) async {
    final controller = CodeController(text: "a");
    addTearDown(controller.dispose);
    final key = GlobalKey<CodeEditorState>();
    await _pump(
      tester,
      CodeEditor(key: key, controller: controller, strings: _strings),
    );
    key.currentState!.goTo(0);
    await tester.pump();
    await press(tester, LogicalKeyboardKey.tab);
    expect(controller.text, "  a");
    await press(tester, LogicalKeyboardKey.escape);
    await press(tester, LogicalKeyboardKey.tab);
    expect(controller.text, "  a");
  });

  testWidgets("completions, problems and lines are reached by key", (
    tester,
  ) async {
    final controller = CodeController(text: "one\ntwo\nthree\n");
    addTearDown(controller.dispose);
    final key = GlobalKey<CodeEditorState>();
    await _pump(
      tester,
      CodeEditor(
        key: key,
        controller: controller,
        strings: _strings,
        problemPlaces: const [(2, 1), (3, 1)],
        assist: CodeAssist(
          completions: (offset, {required asked}) => asked
              ? (
                  start: offset,
                  items: const [
                    CodeCompletion("x", detail: "first"),
                    CodeCompletion("y()", caretBack: 1),
                  ],
                )
              : null,
          signature: (offset) => const CodeSignature(
            label: "f(a, b)",
            parameters: ["a", "b"],
            active: 1,
            description: "what f does",
          ),
        ),
      ),
    );
    key.currentState!.goTo(0);
    await tester.pump();
    await press(tester, LogicalKeyboardKey.f8);
    expect(controller.selection.baseOffset, 4);
    await press(tester, LogicalKeyboardKey.f8);
    expect(controller.selection.baseOffset, 8);
    await press(tester, LogicalKeyboardKey.f8, shift: true);
    expect(controller.selection.baseOffset, 4);

    await press(tester, LogicalKeyboardKey.space, control: true);
    expect(find.text("first"), findsOneWidget);
    await press(tester, LogicalKeyboardKey.arrowDown);
    await press(tester, LogicalKeyboardKey.enter);
    expect(controller.text, "one\ny()two\nthree\n");

    key.currentState!.showParameters();
    await tester.pump();
    expect(find.text("what f does"), findsOneWidget);
    await press(tester, LogicalKeyboardKey.escape);
    expect(find.text("what f does"), findsNothing);

    await press(tester, LogicalKeyboardKey.keyG, control: true);
    await tester.pump();
    await tester.enterText(find.byType(EditableText).first, "3");
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    expect(
      controller.selection.baseOffset,
      controller.text.indexOf("three"),
    );
  });

  testWidgets("finds, steps through the matches and replaces", (tester) async {
    final controller = CodeController(text: "one two One one");
    addTearDown(controller.dispose);
    final changes = <String>[];
    await _pump(
      tester,
      CodeEditor(
        controller: controller,
        strings: _strings,
        onChanged: changes.add,
      ),
    );
    await tester.tapAt(
      tester.getTopLeft(find.byType(EditableText)) + const Offset(1, 5),
    );
    await tester.pump();
    Future<void> button(String label) async {
      await tester.tap(
        find.byWidgetPredicate(
          (w) => w is StudioButton && w.label == label,
        ),
      );
      await tester.pump();
    }

    Finder field(int i) => find.byType(EditableText).at(i);

    await press(tester, LogicalKeyboardKey.keyF, control: true);
    await tester.enterText(field(0), "one");
    await tester.pump();
    expect(find.text("1 of 3"), findsOneWidget);
    await button("Next");
    await button("Next");
    expect(find.text("2 of 3"), findsOneWidget);
    await button("Previous");
    expect(find.text("1 of 3"), findsOneWidget);
    await button("Match case");
    expect(find.text("1 of 2"), findsOneWidget);
    await tester.enterText(field(1), "1");
    await button("Replace");
    expect(controller.text, "1 two One one");
    await button("Replace all");
    expect(controller.text, "1 two One 1");
    expect(find.text("No matches"), findsOneWidget);
    expect(changes.last, controller.text);
    await button("Close");
    expect(find.text("Replace all"), findsNothing);
    // F3 with the bar shut opens it, with what is selected.
    controller.selection = const TextSelection(baseOffset: 2, extentOffset: 5);
    await tester.tapAt(
      tester.getBottomRight(find.byType(CodeEditor)) - const Offset(20, 20),
    );
    await tester.pump(const Duration(seconds: 1));
    controller.selection = const TextSelection(baseOffset: 2, extentOffset: 5);
    await press(tester, LogicalKeyboardKey.f3);
    expect(find.text("1 of 1"), findsOneWidget);
    await press(tester, LogicalKeyboardKey.escape);
    expect(find.text("1 of 1"), findsNothing);
  });

  testWidgets("blocks fold by arrow and chord, and the map scrolls", (
    tester,
  ) async {
    final source = [
      for (var i = 0; i < 40; i++) "block$i {\n  inside$i\n}",
    ].join("\n");
    final controller = CodeController(text: source);
    addTearDown(controller.dispose);
    final key = GlobalKey<CodeEditorState>();
    final lines = <int>[];
    await _pump(
      tester,
      CodeEditor(
        key: key,
        controller: controller,
        strings: _strings,
        breakpoints: const {1},
        currentLine: 1,
        onToggleBreakpoint: lines.add,
      ),
    );
    CodeGutter gutter() => tester.widget(find.byType(CodeGutter));
    await tester.tapAt(
      tester.getTopLeft(find.byType(CodeGutter)) + const Offset(10, 12),
    );
    expect(lines, [1]);
    await tester.tap(find.byKey(const ValueKey(("fold", 1))));
    await tester.pump();
    expect(gutter().lines.take(3), [0, 2, 3]);

    // Going into what is folded opens it.
    key.currentState!.goTo(controller.text.indexOf("inside0"));
    await tester.pump();
    expect(gutter().lines.take(3), [0, 1, 2]);
    await press(
      tester,
      LogicalKeyboardKey.bracketLeft,
      control: true,
      alt: true,
    );
    expect(gutter().lines.take(2), [0, 2]);
    await press(
      tester,
      LogicalKeyboardKey.bracketRight,
      control: true,
      alt: true,
    );
    await press(tester, LogicalKeyboardKey.keyK, control: true);
    await press(tester, LogicalKeyboardKey.digit0, control: true);
    expect(gutter().lines, hasLength(80));
    // A line added above a fold takes the fold with it.
    controller.value = TextEditingValue(
      text: "new\n${controller.text}",
      selection: const TextSelection.collapsed(offset: 4),
    );
    await tester.pump();
    expect(gutter().lines.take(3), [0, 1, 3]);
    await press(tester, LogicalKeyboardKey.keyK, control: true);
    await press(tester, LogicalKeyboardKey.keyJ, control: true);
    expect(gutter().lines, hasLength(121));

    final map = find.byType(Minimap);
    final scroll = tester.widget<Minimap>(map).scroll;
    await tester.tapAt(tester.getCenter(map));
    await tester.pump();
    final at = scroll.offset;
    await tester.drag(map, const Offset(0, -100));
    await tester.pump();
    expect(scroll.offset, isNot(at));
  });

  testWidgets("the minimap has the colors, the frame and the problems", (
    tester,
  ) async {
    final controller = CodeController(
      text: [for (var i = 0; i < 600; i++) "  Int n$i = $i; // count"].join(
        "\n",
      ),
      language: CodeLanguage.maki,
    );
    addTearDown(controller.dispose);
    await _pump(
      tester,
      CodeEditor(
        controller: controller,
        strings: _strings,
        problemPlaces: const [(3, 1), (5, 1), (500, 1)],
        warningLines: const {5},
      ),
    );

    final map = tester.widget<Minimap>(find.byType(Minimap));
    expect(map.errors, {2, 499});
    expect(map.warnings, {4});
    expect(map.spans, isNotEmpty);
    final painted = find.descendant(
      of: find.byType(Minimap),
      matching: find.byType(CustomPaint),
    );
    PaintPattern rect(
      Color color, [
      PaintingStyle style = PaintingStyle.fill,
    ]) => paints
      ..something((method, arguments) {
        if (method != #drawRect) return false;
        final paint = arguments[1] as Paint;
        return paint.style == style &&
            paint.color.toARGB32() == color.toARGB32();
      });
    // The problem's row, words in more than the plain color, and the frame
    // round what is on screen.
    expect(painted, rect(AmpedColors.bad.withValues(alpha: 0.35)));
    final color = AmpedColors.syntax[map.spans.first.kind]!;
    expect(painted, rect(color.withValues(alpha: 0.75)));
    expect(painted, rect(AmpedColors.accentSoft, PaintingStyle.stroke));

    // Far down, the map has moved with the text and the frame stays in it.
    map.scroll.jumpTo(map.scroll.position.maxScrollExtent);
    await tester.pump();
    final height = tester.getSize(find.byType(Minimap)).height;
    expect(
      Minimap.shiftFor(map.scroll, 600 * Minimap.row, height),
      600 * Minimap.row - height,
    );
    await tester.drag(find.byType(Minimap), const Offset(0, -100));
    await tester.pump();
    expect(map.scroll.offset, lessThan(map.scroll.position.maxScrollExtent));
  });

  testWidgets("the minimap stays when long lines wrap", (tester) async {
    // Few enough lines to fit, until they are wrapped.
    final controller = CodeController(
      text: [for (var i = 0; i < 12; i++) "word " * 120].join("\n"),
    );
    addTearDown(controller.dispose);
    await _pump(
      tester,
      CodeEditor(controller: controller, strings: _strings, wrap: true),
    );
    final map = tester.widget<Minimap>(find.byType(Minimap));
    final layout = tester.widget<CodeGutter>(find.byType(CodeGutter)).layout;
    // The map has the rows the editor has.
    expect(map.layout.heights, layout.heights);
    expect(layout.top(1), greaterThan(map.lineHeight));

    // A click at the foot of the map's text goes to the foot of the code.
    final foot = layout.height / map.lineHeight * Minimap.row;
    await tester.tapAt(
      tester.getTopLeft(find.byType(Minimap)) + Offset(30, foot - 1),
    );
    await tester.pump();
    expect(
      map.scroll.offset,
      greaterThan(map.scroll.position.viewportDimension),
    );
  });

  testWidgets("a name is told under the pointer and gone to", (tester) async {
    final controller = CodeController(
      text: "count = 1",
      language: CodeLanguage.maki,
    );
    addTearDown(controller.dispose);
    final asked = <int>[];
    final key = GlobalKey<CodeEditorState>();
    await _pump(
      tester,
      CodeEditor(
        key: key,
        controller: controller,
        strings: _strings,
        assist: CodeAssist(
          hover: (offset) =>
              offset < 5 ? const CodeHover(docs: "Int count") : null,
          goToDefinition: asked.add,
          findReferences: asked.add,
          rename: asked.add,
        ),
      ),
    );
    final start =
        tester.getTopLeft(find.byType(EditableText)) + const Offset(8, 8);
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    addTearDown(mouse.removePointer);
    await mouse.addPointer(location: Offset.zero);
    await mouse.moveTo(start);
    await tester.pump();
    expect(find.text("Int count"), findsOneWidget);
    await mouse.moveTo(Offset.zero);
    await tester.pump();
    expect(find.text("Int count"), findsNothing);

    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.tapAt(start);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await tester.pump(const Duration(seconds: 1));
    await press(tester, LogicalKeyboardKey.f12);
    await press(tester, LogicalKeyboardKey.f12, shift: true);
    await press(tester, LogicalKeyboardKey.f2);
    expect(asked, hasLength(4));
    key.currentState!.toggleLineComment();
    expect(controller.text, "// count = 1");
    // Another document and another controller start afresh.
    final other = CodeController(text: "x");
    addTearDown(other.dispose);
    await _pump(
      tester,
      CodeEditor(key: key, controller: other, strings: _strings),
    );
    await _pump(
      tester,
      CodeEditor(
        key: key,
        controller: other,
        strings: _strings,
        documentKey: "b",
      ),
    );
    expect(
      tester.widget<CodeGutter>(find.byType(CodeGutter)).lines,
      [0],
    );
  });
}

import "package:amped_shared_ui/design.dart";
import "package:flutter/gestures.dart";
import "package:flutter/services.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";

Future<void> _pump(WidgetTester tester, Widget child) => tester.pumpWidget(
  MaterialApp(
    home: Scaffold(body: child),
  ),
);

Future<TestGesture> _hover(WidgetTester tester, Finder over) async {
  final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
  await mouse.addPointer(location: Offset.zero);
  addTearDown(mouse.removePointer);
  await mouse.moveTo(tester.getCenter(over));
  await tester.pumpAndSettle();
  return mouse;
}

const _entries = <StudioMenuEntry<int>>[
  StudioMenuEntry.heading("Heading"),
  StudioMenuEntry(value: 1, label: "One", icon: StudioIcon.save),
  StudioMenuEntry.separator(),
  StudioMenuEntry(value: 2, label: "Two", check: StudioCheck.checked),
  StudioMenuEntry(
    value: 3,
    label: "Three",
    check: StudioCheck.changed,
    radio: true,
  ),
  StudioMenuEntry(value: 4, label: "Four", enabled: false),
];

void main() {
  testWidgets("a button is pressed by pointer and keyboard", (tester) async {
    var presses = 0;
    final focus = FocusNode();
    addTearDown(focus.dispose);
    await _pump(
      tester,
      Column(
        children: [
          StudioButton(
            label: "Go",
            icon: StudioIcon.play,
            focusNode: focus,
            onPressed: () => presses++,
          ),
          StudioButton(
            label: "On",
            icon: StudioIcon.soundOff,
            pressedIcon: StudioIcon.soundOn,
            pressed: true,
            compact: true,
            onPressed: () {},
          ),
          const StudioButton(
            label: "Off",
            icon: StudioIcon.pause,
            iconOnly: true,
            onPressed: null,
          ),
        ],
      ),
    );
    await tester.tap(find.text("Go"));
    await _hover(tester, find.text("Go"));
    FocusManager.instance.highlightStrategy =
        FocusHighlightStrategy.alwaysTraditional;
    addTearDown(
      () => FocusManager.instance.highlightStrategy =
          FocusHighlightStrategy.automatic,
    );
    focus.requestFocus();
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    expect(presses, 3);
  });

  testWidgets("a menu takes a choice, not a disabled one, and closes", (
    tester,
  ) async {
    final chosen = <int>[];
    var closed = 0;
    await _pump(
      tester,
      Align(
        alignment: Alignment.topLeft,
        child: SizedBox(
          width: 220,
          child: StudioMenuBox<int>(
            entries: _entries,
            joined: false,
            onSelected: chosen.add,
            onClose: () => closed++,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text("One"));
    await tester.tap(find.text("Four"));
    await _hover(tester, find.text("Two"));
    expect(chosen, [1]);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    expect(closed, 1);
  });

  testWidgets("a flared menu draws its top edge", (tester) async {
    final width = ValueNotifier<double>(60);
    addTearDown(width.dispose);
    await _pump(
      tester,
      Center(
        child: SizedBox(
          width: 220,
          child: StudioMenuBox<int>(
            entries: _entries,
            flared: true,
            attachWidth: width,
            onSelected: (_) {},
            onClose: () {},
          ),
        ),
      ),
    );
    width.value = 500;
    await tester.pumpAndSettle();
    expect(find.text("Heading"), findsOneWidget);
  });

  testWidgets("a dropdown opens, chooses and closes", (tester) async {
    final chosen = <int>[];
    await _pump(
      tester,
      Align(
        alignment: Alignment.topLeft,
        child: SizedBox(
          width: 200,
          child: StudioDropdown<int>(
            label: "Pick",
            leading: StudioIcon.presets,
            entries: _entries,
            onSelected: chosen.add,
          ),
        ),
      ),
    );
    await _hover(tester, find.text("Pick"));
    await tester.tap(find.text("Pick"));
    await tester.pumpAndSettle();
    await tester.tap(find.text("One"));
    await tester.pumpAndSettle();
    expect(chosen, [1]);
    expect(find.text("One"), findsNothing);
    await tester.tap(find.text("Pick"));
    await tester.pumpAndSettle();
    await tester.tapAt(const Offset(700, 500));
    await tester.pumpAndSettle();
    expect(find.text("One"), findsNothing);
  });

  testWidgets("a disabled dropdown does not open", (tester) async {
    await _pump(
      tester,
      Align(
        alignment: Alignment.topLeft,
        child: SizedBox(
          width: 200,
          child: StudioDropdown<int>(
            label: "Pick",
            enabled: false,
            entries: _entries,
            onSelected: (_) {},
          ),
        ),
      ),
    );
    await tester.tap(find.text("Pick"));
    await tester.pumpAndSettle();
    expect(find.text("One"), findsNothing);
  });

  testWidgets("a field is typed in, up to its length", (tester) async {
    final text = TextEditingController();
    addTearDown(text.dispose);
    var submitted = "";
    await _pump(
      tester,
      AmpedTextField(
        controller: text,
        maxLength: 3,
        semanticLabel: "Name",
        onSubmitted: (value) => submitted = value,
      ),
    );
    await tester.showKeyboard(find.byType(EditableText));
    tester.testTextInput.enterText("abcdef");
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump();
    expect(text.text, "abc");
    expect(submitted, "abc");
  });

  testWidgets("a box is ticked", (tester) async {
    bool? ticked;
    await _pump(
      tester,
      Column(
        children: [
          StudioCheckbox(
            value: false,
            label: "Loop",
            onChanged: (v) => ticked = v,
          ),
          const StudioCheckbox(value: true, label: "Fixed", onChanged: null),
        ],
      ),
    );
    await tester.tap(find.text("Loop"));
    expect(ticked, isTrue);
  });

  testWidgets("a slider is tapped, dragged and keyed", (tester) async {
    var value = 5;
    await _pump(
      tester,
      StatefulBuilder(
        builder: (context, setState) => Column(
          children: [
            SizedBox(
              width: 216,
              child: StudioSlider(
                value: value,
                min: 0,
                max: 10,
                onChanged: (v) => setState(() => value = v),
              ),
            ),
            const StudioSlider(value: 1, min: 0, max: 2, onChanged: null),
          ],
        ),
      ),
    );
    final slider = find.byType(StudioSlider).first;
    await tester.tapAt(
      tester.getTopLeft(slider) + const Offset(215, 10),
    );
    await tester.pump();
    expect(value, 10);
    await tester.drag(slider, const Offset(-300, 0));
    await tester.pump();
    expect(value, 0);
    Focus.of(
      tester.element(
        find.descendant(of: slider, matching: find.byType(MouseRegion)).first,
      ),
    ).requestFocus();
    await tester.pump();
    for (final (key, expected) in [
      (LogicalKeyboardKey.arrowRight, 1),
      (LogicalKeyboardKey.arrowUp, 2),
      (LogicalKeyboardKey.arrowLeft, 1),
      (LogicalKeyboardKey.arrowDown, 0),
      (LogicalKeyboardKey.end, 10),
      (LogicalKeyboardKey.home, 0),
      (LogicalKeyboardKey.keyA, 0),
    ]) {
      await tester.sendKeyEvent(key);
      await tester.pump();
      expect(value, expected, reason: "$key");
    }
  });

  testWidgets("a tool button slides its label out under the pointer", (
    tester,
  ) async {
    var presses = 0;
    final out = ValueNotifier<double>(0);
    addTearDown(out.dispose);
    Widget bar({bool held = false}) => Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        ToolButton(
          label: "Undo",
          icon: StudioIcon.undo,
          lit: true,
          pressedIcon: StudioIcon.redo,
          onPressed: () => presses++,
        ),
        ToolButton(
          label: "Menu",
          icon: StudioIcon.open,
          atEnd: true,
          held: held,
          flared: true,
          widthOut: out,
          tapGroup: "menu",
          onPressed: () {},
        ),
        ToolButton(
          label: "Plain",
          icon: StudioIcon.copy,
          held: held,
          onPressed: () {},
        ),
      ],
    );
    await _pump(tester, bar());
    final mouse = await _hover(tester, find.byType(ToolButton).first);
    expect(find.text("Undo"), findsWidgets);
    await tester.tapAt(tester.getCenter(find.byType(ToolButton).first));
    expect(presses, 1);
    await mouse.moveTo(const Offset(400, 500));
    await tester.pumpAndSettle();
    await _pump(tester, bar(held: true));
    await tester.pumpAndSettle();
    expect(out.value, greaterThan(38));
    await _pump(tester, bar());
    await tester.pumpAndSettle();
  });

  testWidgets("a tab bar picks a tab", (tester) async {
    int? picked;
    await _pump(
      tester,
      StudioTabs(
        labels: const ["First", "Second"],
        selected: 0,
        onSelected: (i) => picked = i,
      ),
    );
    await _hover(tester, find.text("Second"));
    await tester.tap(find.text("Second"));
    expect(picked, 1);
  });

  testWidgets("a tool button with more is held down or right clicked", (
    tester,
  ) async {
    var presses = 0;
    var holds = 0;
    await _pump(
      tester,
      Align(
        alignment: Alignment.topLeft,
        child: ToolButton(
          label: "Shape",
          iconWidget: const Icon(Icons.crop_square, size: 18),
          onHold: () => holds++,
          onPressed: () => presses++,
        ),
      ),
    );
    await tester.longPress(find.byType(ToolButton));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(ToolButton), buttons: kSecondaryButton);
    await tester.pumpAndSettle();
    expect((presses, holds), (0, 2));
  });

  testWidgets("a dialog answers by button or Escape", (tester) async {
    var cancelled = 0;
    await _pump(
      tester,
      StudioDialogBox(
        title: "Sure?",
        body: "This is final.",
        content: const Hint("Small print", hot: true),
        onCancel: () => cancelled++,
        actions: [
          StudioButton(label: "No", autofocus: true, onPressed: () {}),
        ],
      ),
    );
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    expect(cancelled, 1);
  });

  testWidgets("unstyled text in a dialog takes the dialog's style", (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: StudioDialogBox(
          title: "Title",
          body: "Body",
          content: const Text("Content"),
          actions: const [],
          onCancel: () {},
        ),
      ),
    );
    final style = DefaultTextStyle.of(
      tester.element(find.text("Content")),
    ).style;
    expect(style.decoration, isNot(TextDecoration.underline));
    expect(style.fontSize, lessThan(24));
  });

  testWidgets("a panel has a title, an action and its children", (
    tester,
  ) async {
    await _pump(
      tester,
      const StudioPanel(
        title: "Colors",
        action: Hint("Reset"),
        children: [Hint("Body")],
      ),
    );
    expect(find.text("Colors"), findsOneWidget);
    expect(find.text("Reset"), findsOneWidget);
    expect(find.text("Body"), findsOneWidget);
  });

  test("an icon is drawn in its color, dashed if asked", () {
    final svg = StudioIcon.check.svg(const Color(0xFF336699), dash: "3 3");
    expect(svg, contains('stroke="#336699"'));
    expect(svg, contains('stroke-dasharray="3 3"'));
  });
}

import "package:amped_studio_ui/amped_studio_ui.dart";
import "package:flutter/gestures.dart";
import "package:flutter/services.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";

Widget _app(Widget child) => MaterialApp(home: Scaffold(body: child));

void main() {
  group("SplitBar", () {
    testWidgets("reports drags along its axis", (tester) async {
      final drags = <double>[];
      await tester.pumpWidget(
        _app(
          Center(
            child: SplitBar(
              axis: Axis.horizontal,
              semanticLabel: "Resize",
              thickness: 10,
              onDrag: drags.add,
              builder: (context, lit) => const SizedBox(height: 100),
            ),
          ),
        ),
      );
      await tester.drag(find.bySemanticsLabel("Resize"), const Offset(30, 0));
      expect(drags.fold<double>(0, (a, b) => a + b), greaterThan(0));
    });

    testWidgets("a column's bar drags vertically", (tester) async {
      final drags = <double>[];
      await tester.pumpWidget(
        _app(
          Center(
            child: SplitBar(
              axis: Axis.vertical,
              semanticLabel: "Resize",
              thickness: 10,
              onDrag: drags.add,
              builder: (context, lit) => const SizedBox(width: 100),
            ),
          ),
        ),
      );
      await tester.drag(find.bySemanticsLabel("Resize"), const Offset(0, 30));
      expect(drags.fold<double>(0, (a, b) => a + b), greaterThan(0));
    });

    testWidgets("arrow keys nudge, and the bar lights while focused", (
      tester,
    ) async {
      final nudges = <int>[];
      final lit = <bool>[];
      await tester.pumpWidget(
        _app(
          Center(
            child: SplitBar(
              axis: Axis.horizontal,
              semanticLabel: "Resize",
              thickness: 10,
              onDrag: (_) {},
              onNudge: nudges.add,
              builder: (context, on) {
                lit.add(on);
                return const SizedBox(height: 100);
              },
            ),
          ),
        ),
      );
      Focus.of(tester.element(find.byType(SizedBox).last)).requestFocus();
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
      expect(nudges, [1, -1]);
      expect(lit.last, isTrue);
    });

    testWidgets("a vertical bar takes the up and down arrows", (tester) async {
      final nudges = <int>[];
      await tester.pumpWidget(
        _app(
          Center(
            child: SplitBar(
              axis: Axis.vertical,
              semanticLabel: "Resize",
              thickness: 10,
              onDrag: (_) {},
              onNudge: nudges.add,
              builder: (context, on) => const SizedBox(width: 100),
            ),
          ),
        ),
      );
      Focus.of(tester.element(find.byType(SizedBox).last)).requestFocus();
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
      expect(nudges, [1, -1]);
    });

    testWidgets("the pointer over the bar lights it", (tester) async {
      final lit = <bool>[];
      await tester.pumpWidget(
        _app(
          Center(
            child: SplitBar(
              axis: Axis.horizontal,
              semanticLabel: "Resize",
              thickness: 10,
              onDrag: (_) {},
              builder: (context, on) {
                lit.add(on);
                return const SizedBox(height: 100);
              },
            ),
          ),
        ),
      );
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: Offset.zero);
      await mouse.moveTo(tester.getCenter(find.bySemanticsLabel("Resize")));
      await tester.pump();
      expect(lit.last, isTrue);
      await mouse.moveTo(const Offset(700, 500));
      await tester.pump();
      expect(lit.last, isFalse);
    });

    testWidgets("without onNudge the keys are left alone", (tester) async {
      await tester.pumpWidget(
        _app(
          SplitBar(
            axis: Axis.horizontal,
            semanticLabel: "Resize",
            thickness: 10,
            onDrag: (_) {},
            builder: (context, on) => const SizedBox(height: 100),
          ),
        ),
      );
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    });
  });

  group("SplitPane", () {
    for (final axis in Axis.values) {
      testWidgets("the bar resizes the panes along $axis", (tester) async {
        await tester.pumpWidget(
          _app(
            SplitPane(
              axis: axis,
              resizeLabel: "Resize the split",
              first: const SizedBox.expand(key: Key("first")),
              second: const SizedBox.expand(key: Key("second")),
            ),
          ),
        );
        double size() {
          final s = tester.getSize(find.byKey(const Key("first")));
          return axis == Axis.horizontal ? s.width : s.height;
        }

        final before = size();
        final offset = axis == Axis.horizontal
            ? const Offset(60, 0)
            : const Offset(0, 40);
        await tester.drag(find.bySemanticsLabel("Resize the split"), offset);
        await tester.pump();
        expect(size(), greaterThan(before));
        // It never squeezes a pane away.
        await tester.drag(
          find.bySemanticsLabel("Resize the split"),
          offset * -100,
        );
        await tester.pump();
        expect(size(), greaterThanOrEqualTo(120));
      });
    }

    testWidgets("a small space still lays out", (tester) async {
      await tester.pumpWidget(
        _app(
          const SizedBox(
            width: 100,
            child: SplitPane(
              axis: Axis.horizontal,
              resizeLabel: "Resize",
              first: SizedBox.expand(),
              second: SizedBox.expand(),
            ),
          ),
        ),
      );
      expect(tester.takeException(), isNull);
    });
  });

  group("StudioTabStrip", () {
    testWidgets("shows tabs, marks unsaved ones, activates and closes", (
      tester,
    ) async {
      final activated = <String>[];
      final closed = <String>[];
      await tester.pumpWidget(
        _app(
          StudioTabStrip(
            tabs: const [
              StudioTab(id: "a/one.m", title: "one.m", unsaved: true),
              StudioTab(id: "two.xml", title: "two.xml"),
            ],
            activeId: "two.xml",
            onActivate: activated.add,
            onClose: closed.add,
            unsavedLabel: "Not saved",
            closeLabel: (title) => "Close $title",
          ),
        ),
      );
      expect(find.byTooltip("Not saved"), findsOneWidget);
      await tester.tap(find.text("one.m"));
      await tester.tap(find.byTooltip("Close two.xml"));
      expect(activated, ["a/one.m"]);
      expect(closed, ["two.xml"]);
    });
  });

  group("PanelHeader", () {
    testWidgets("shows the title and its actions", (tester) async {
      await tester.pumpWidget(
        _app(
          const PanelHeader(
            title: "Console",
            actions: [Icon(Icons.clear)],
          ),
        ),
      );
      expect(find.text("Console"), findsOneWidget);
      expect(find.byIcon(Icons.clear), findsOneWidget);
    });
  });

  testWidgets("StudioTabStrip marks preview tabs and errors, and moves tabs", (
    tester,
  ) async {
    final moves = <(String, String)>[];
    final closed = <String>[];
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: StudioTabStrip(
            tabs: const [
              StudioTab(id: "a", title: "A", preview: true),
              StudioTab(id: "b", title: "B", error: true),
            ],
            activeId: "a",
            onActivate: (_) {},
            onClose: closed.add,
            onMove: (id, onto) => moves.add((id, onto)),
            unsavedLabel: "Unsaved",
            errorLabel: "Errors",
            closeLabel: (title) => "Close $title",
          ),
        ),
      ),
    );
    expect(
      tester.widget<Text>(find.text("A")).style?.fontStyle,
      FontStyle.italic,
    );
    expect(find.byTooltip("Errors"), findsOneWidget);
    final to = tester.getCenter(find.text("B"));
    final drag = await tester.startGesture(tester.getCenter(find.text("A")));
    await drag.moveTo(to);
    await tester.pump();
    await drag.up();
    await tester.pumpAndSettle();
    expect(moves, [("a", "b")]);
    await tester.tap(find.text("B"), buttons: kTertiaryButton);
    expect(closed, ["b"]);
  });
}

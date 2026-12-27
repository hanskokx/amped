import "package:amped_shared_ui/design.dart";
import "package:flutter/gestures.dart";
import "package:flutter/widgets.dart";
import "package:flutter_test/flutter_test.dart";

final String _termFiller = List.filled(30, "Filler.\n").join("\n");

final List<GuideTopic> _termTopics = [
  GuideTopic(
    id: "melt",
    title: "Melting",
    markdown: "## Melting\n\n$_termFiller\nLetters wear: `fade` and `other`.\n",
  ),
  GuideTopic(
    id: "frame",
    title: "Frames",
    markdown:
        "## Frames\n\n$_termFiller\n"
        "| Output | Meaning |\n| --- | --- |\n"
        "| `fade` (number) | how much is left |\n"
        "| `bass`, `atan2(y, x)` `sin cos` | several names |\n\n$_termFiller",
  ),
];

void main() {
  Future<void> open(WidgetTester tester) async {
    tester.view
      ..physicalSize = const Size(400, 600)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        // The guide's text can be selected, which needs an overlay.
        child: Overlay(
          initialEntries: [
            OverlayEntry(
              builder: (context) => StudioGuide(
                title: "Reference",
                searchLabel: "Search",
                noMatches: "None",
                highlight: (code) => [TextSpan(text: code)],
                onLink: (_) {},
                linkTerms: true,
                sections: [
                  GuideSection(
                    label: "R",
                    allLabel: "All topics",
                    topics: _termTopics,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
    await tester.tap(find.text("Melting"));
    await tester.pumpAndSettle();
    await tester.drag(
      find.byType(SingleChildScrollView),
      const Offset(0, -999),
    );
    await tester.pumpAndSettle();
  }

  double scrolled(WidgetTester tester) => tester
      .state<ScrollableState>(find.byType(Scrollable).first)
      .position
      .pixels;

  testWidgets("a name goes to its entry, and back to where it was", (
    tester,
  ) async {
    await open(tester);
    final was = scrolled(tester);
    expect(find.text("Back"), findsNothing);

    await tester.tapOnText(find.textRange.ofSubstring("fade"));
    await tester.pumpAndSettle();
    expect(find.textContaining("how much is left"), findsOneWidget);
    // The entry's row is at the top of the view.
    expect(
      tester.getTopLeft(find.textContaining("how much is left")).dy,
      lessThan(200),
    );

    await tester.tap(find.text("Back"));
    await tester.pumpAndSettle();
    expect(find.textContaining("Letters wear"), findsOneWidget);
    expect(scrolled(tester), was);
    expect(find.text("Back"), findsNothing);
  });

  testWidgets("hovering a name shows its entry", (tester) async {
    await open(tester);
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: Offset.zero);
    addTearDown(mouse.removePointer);

    final name = find.textRange.ofSubstring("fade").evaluate().single;
    final box = name.renderObject.getBoxesForSelection(
      TextSelection(
        baseOffset: name.textRange.start,
        extentOffset: name.textRange.end,
      ),
    );
    await mouse.moveTo(
      name.renderObject.localToGlobal(box.first.toRect().center),
    );
    await tester.pump();
    expect(find.textContaining("how much is left"), findsOneWidget);

    await mouse.moveTo(Offset.zero);
    await tester.pump();
    expect(find.textContaining("how much is left"), findsNothing);
  });

  test("finds the names a reference's tables define", () {
    expect(
      guideTerms(_termTopics).keys,
      unorderedEquals(["fade", "bass", "atan2", "sin", "cos"]),
    );
  });
}

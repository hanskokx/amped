import "package:amped_studio_ui/amped_studio_ui.dart";
import "package:flutter/widgets.dart";
import "package:flutter_test/flutter_test.dart";

void main() {
  final links = <String>[];

  Future<void> show(WidgetTester tester) async {
    links.clear();
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: MediaQuery(
          data: const MediaQueryData(),
          child: Overlay.wrap(
            child: StudioGuide(
              title: "Reference",
              searchLabel: "Search",
              noMatches: "Nothing matches.",
              highlight: (code) => [TextSpan(text: code)],
              onLink: links.add,
              sections: [
                const GuideSection(
                  label: "Guides",
                  allLabel: "All guides",
                  topics: [
                    GuideTopic(
                      id: "start",
                      title: "Start",
                      markdown:
                          "# Start\n\n[next](more), [there](#deep-down), "
                          "[out](https://example.com)",
                    ),
                  ],
                ),
                GuideSection(
                  label: "Classes",
                  allLabel: "All classes",
                  topics: [
                    GuideTopic(
                      id: "more",
                      title: "More",
                      markdown: "# More\n\n## Deep down\n\nThe end.",
                      note: (query) => query.isEmpty ? "a note" : query,
                    ),
                    GuideTopic(
                      id: "drawn",
                      title: "Drawn",
                      markdown: "# Drawn",
                      article: (context, style, onLink) =>
                          const Text("Its own article"),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> tap(WidgetTester tester, String text) async {
    await tester.tap(find.text(text));
    await tester.pumpAndSettle();
  }

  Finder says(String text) => find.textContaining(text, findRichText: true);

  testWidgets("a topic opens from its tab's list and goes back", (
    tester,
  ) async {
    await show(tester);
    await tap(tester, "Classes");
    expect(find.text("a note"), findsOneWidget);
    await tap(tester, "Drawn");
    expect(find.text("Its own article"), findsOneWidget);
    await tap(tester, "All classes");
    expect(find.text("More"), findsOneWidget);
  });

  testWidgets("the search filters the tab's topics", (tester) async {
    await show(tester);
    expect(find.text("Search"), findsOneWidget);
    await tester.enterText(find.byType(EditableText), "nothing like it");
    await tester.pump();
    expect(find.text("Nothing matches."), findsOneWidget);
    expect(find.text("Search"), findsNothing);
  });

  for (final link in ["next", "there"]) {
    testWidgets("the link $link leads to a topic of another tab", (
      tester,
    ) async {
      await show(tester);
      await tap(tester, "Start");
      await tester.tapOnText(find.textRange.ofSubstring(link));
      await tester.pumpAndSettle();
      expect(says("The end."), findsOneWidget);
      expect(find.text("All classes"), findsOneWidget);
      expect(links, isEmpty);
    });
  }

  testWidgets("a link to no topic leaves the guide", (tester) async {
    await show(tester);
    await tap(tester, "Start");
    await tester.tapOnText(find.textRange.ofSubstring("out"));
    expect(links, ["https://example.com"]);
  });
}

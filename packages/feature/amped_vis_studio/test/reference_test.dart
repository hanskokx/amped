import "package:amped_vis_studio/src/reference/reference_view.dart";
import "package:flutter/gestures.dart";
import "package:flutter/widgets.dart";
import "package:flutter_test/flutter_test.dart";

const _markdown = """
# The language

Intro with **bold**, *italic*, `code` and a [link out](other.md) and a
[jump](#second-part).  
After a break.

## First part

### A detail

- one
- two
  - nested
    - deeper

1. first
2. second

> A quoted note
> over lines.

---

| Name | Meaning |
| ---- | ------- |
| `a` | the first |
| `b` | the second |

```
shape
  points 4
```

#### Small heading

##### Smaller

###### Smallest

## Second part

Closing words.
""";

/// The first link span under [span] that reads [text].
TextSpan? _find(InlineSpan span, String text) {
  if (span is! TextSpan) return null;
  if (span.recognizer != null && span.toPlainText() == text) return span;
  for (final child in span.children ?? const <InlineSpan>[]) {
    final found = _find(child, text);
    if (found != null) return found;
  }
  return null;
}

/// Taps the link whose text is [text], as a click on it would.
void tapSpan(WidgetTester tester, String text) {
  for (final paragraph in tester.widgetList<RichText>(find.byType(RichText))) {
    final span = _find(paragraph.text, text);
    if (span != null) {
      (span.recognizer! as TapGestureRecognizer).onTap!();
      return;
    }
  }
  fail("No link says $text");
}

void main() {
  Future<List<Uri>> show(
    WidgetTester tester, {
    double width = 800,
    String markdown = _markdown,
  }) async {
    final links = <Uri>[];
    tester.view
      ..physicalSize = Size(width, 1600)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: MediaQuery(
          data: MediaQueryData(size: Size(width, 1600)),
          child: Overlay.wrap(
            child: ReferenceView(markdown: markdown, onLink: links.add),
          ),
        ),
      ),
    );
    return links;
  }

  Future<void> open(WidgetTester tester, String topic) async {
    await tester.tap(find.text(topic));
    await tester.pumpAndSettle();
  }

  testWidgets("lists a topic for the introduction and for each section", (
    tester,
  ) async {
    await show(tester);
    for (final title in ["The language", "First part", "Second part"]) {
      expect(find.text(title), findsOneWidget);
    }
  });

  testWidgets("a section's article shows every kind of block", (tester) async {
    await show(tester, width: 400);
    await open(tester, "First part");
    for (final text in [
      "A detail",
      "A quoted note",
      "nested",
      "deeper",
      "second",
      "Small heading",
      "Smallest",
      "the first",
      "Meaning",
      "points 4",
    ]) {
      expect(
        find.textContaining(text, findRichText: true),
        findsWidgets,
        reason: text,
      );
    }
    await open(tester, "All topics");
    expect(find.text("Second part"), findsOneWidget);
  });

  testWidgets("the search finds topics by what they say", (tester) async {
    await show(tester);
    await tester.enterText(find.byType(EditableText), "closing words");
    await tester.pump();
    expect(find.text("Second part"), findsOneWidget);
    expect(find.text("First part"), findsNothing);
    await tester.enterText(find.byType(EditableText), "zzzz");
    await tester.pump();
    expect(find.text("Nothing in the reference matches."), findsOneWidget);
  });

  testWidgets("a link to another file goes out, resolved against the repo", (
    tester,
  ) async {
    final links = await show(tester);
    await open(tester, "The language");
    tapSpan(tester, "link out");
    expect(links.single, referenceBase.resolve("other.md"));
  });

  testWidgets("a link to another section opens its topic", (tester) async {
    final links = await show(tester);
    await open(tester, "The language");
    tapSpan(tester, "jump");
    await tester.pumpAndSettle();
    expect(links, isEmpty);
    expect(
      find.textContaining("Closing words.", findRichText: true),
      findsOneWidget,
    );
  });

  testWidgets("new text replaces the old", (tester) async {
    await show(tester);
    await show(tester, markdown: "# Another\n\nText.");
    expect(find.text("Another"), findsOneWidget);
    expect(find.text("First part"), findsNothing);
  });
}

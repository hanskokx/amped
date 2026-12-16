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
  Future<List<Uri>> show(WidgetTester tester, {double width = 800}) async {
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
          child: SingleChildScrollView(
            child: ReferenceView(markdown: _markdown, onLink: links.add),
          ),
        ),
      ),
    );
    return links;
  }

  testWidgets("shows every kind of block, with a table of contents", (
    tester,
  ) async {
    await show(tester);
    for (final text in [
      "The language",
      "Contents",
      "First part",
      "A detail",
      "A quoted note",
      "nested",
      "deeper",
      "second",
      "Small heading",
      "Smallest",
      "Closing words.",
      "the first",
      "Meaning",
    ]) {
      expect(
        find.textContaining(text, findRichText: true),
        findsWidgets,
        reason: text,
      );
    }
    expect(find.textContaining("points 4", findRichText: true), findsOneWidget);
  });

  testWidgets("the contents fall in one column when narrow", (tester) async {
    await show(tester, width: 400);
    expect(find.text("Contents"), findsOneWidget);
    expect(find.text("Second part"), findsWidgets);
  });

  testWidgets("a link to another file goes out, resolved against the repo", (
    tester,
  ) async {
    final links = await show(tester);
    tapSpan(tester, "link out");
    expect(links.single, referenceBase.resolve("other.md"));
  });

  testWidgets("a link to a section scrolls there instead", (tester) async {
    final links = await show(tester);
    tapSpan(tester, "jump");
    await tester.pump();
    expect(links, isEmpty);
    tapSpan(tester, "First part");
    await tester.pump();
    expect(links, isEmpty);
  });

  testWidgets("new text replaces the old", (tester) async {
    final links = await show(tester);
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: ReferenceView(markdown: "# Another\n\nText.", onLink: links.add),
      ),
    );
    expect(find.text("Another"), findsOneWidget);
    expect(find.textContaining("The language"), findsNothing);
  });
}

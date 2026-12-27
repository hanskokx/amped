import "package:amped_shared_ui/design.dart";
import "package:flutter/widgets.dart";
import "package:flutter_test/flutter_test.dart";

const _markdown = """
# Title

A [link out](other.md) and a [jump](#far-away).

| a | b |
| --- | --- |
| 1 | 2 |

```
code
```

> quoted

- item

---

## Far away
""";

void main() {
  testWidgets("a tap on a link's words reports it", (tester) async {
    final links = <String>[];
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: SingleChildScrollView(
          child: MarkdownView(
            markdown: _markdown,
            onLink: links.add,
            style: MarkdownStyle(
              body: const TextStyle(fontSize: 14),
              code: const TextStyle(fontSize: 12),
              link: const TextStyle(),
              line: const Color(0xFF000000),
              codeBackground: const Color(0xFF000000),
              heading: (rem) => TextStyle(fontSize: 14 * rem),
              highlight: (code) => [TextSpan(text: code)],
              fitTables: true,
            ),
          ),
        ),
      ),
    );
    await tester.tapOnText(find.textRange.ofSubstring("link out"));
    await tester.tapOnText(find.textRange.ofSubstring("jump"));
    expect(links, ["other.md"]);
  });

  testWidgets("a paragraph the source wraps flows as one", (tester) async {
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: SingleChildScrollView(
          child: MarkdownView(
            markdown: """
Wrapped in
the source, with [a
link](other.md).

- an item
  that goes on

Broken on purpose\\
here.
""",
            onLink: (_) {},
            style: MarkdownStyle(
              body: const TextStyle(fontSize: 14),
              code: const TextStyle(fontSize: 12),
              link: const TextStyle(),
              line: const Color(0xFF000000),
              codeBackground: const Color(0xFF000000),
              heading: (rem) => TextStyle(fontSize: 14 * rem),
              highlight: (code) => [TextSpan(text: code)],
            ),
          ),
        ),
      ),
    );
    expect(
      find.text("Wrapped in the source, with a link.", findRichText: true),
      findsOneWidget,
    );
    expect(
      find.text("an item that goes on", findRichText: true),
      findsOneWidget,
    );
    expect(
      find.text("Broken on purpose\nhere.", findRichText: true),
      findsOneWidget,
    );
  });

  testWidgets("quotes and angle brackets read as they are written", (
    tester,
  ) async {
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: SingleChildScrollView(
          child: MarkdownView(
            markdown: """
as in "Artist - Song", <2 s & **"bold"** [a "link"](x.md) `"code" &amp;`

```
"fenced" <b>
```
""",
            onLink: (_) {},
            style: MarkdownStyle(
              body: const TextStyle(fontSize: 14),
              code: const TextStyle(fontSize: 12),
              link: const TextStyle(),
              line: const Color(0xFF000000),
              codeBackground: const Color(0xFF000000),
              heading: (rem) => TextStyle(fontSize: 14 * rem),
              highlight: (code) => [TextSpan(text: code)],
              fitTables: true,
            ),
          ),
        ),
      ),
    );
    final shown = tester
        .widgetList<RichText>(find.byType(RichText))
        .map((text) => text.text.toPlainText())
        .join("\n");
    expect(
      shown,
      contains('as in "Artist - Song", <2 s & "bold" a "link" "code" &amp;'),
    );
    expect(shown, contains('"fenced" <b>'));
  });
}

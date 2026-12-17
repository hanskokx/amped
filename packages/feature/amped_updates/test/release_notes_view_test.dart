import "package:amped_updates/src/update_info.dart";
import "package:amped_updates/src/widgets/release_notes_view.dart";
import "package:flutter/gestures.dart";
import "package:flutter/services.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";

void main() {
  const notes = """
# Heading

Some **bold**, *italic*, ~~gone~~ and `code` with <kbd>Ctrl</kbd><!-- hidden -->
and a [site](https://example.com/a), a [local](file:///x), line  
break and ![pic](https://x/y.png).

- one
- two

3. third
4. fourth

> quoted

```
fenced
```

---

| a | b |
|---|---|
| 1 | 2 |
| 3 |
""";

  Future<List<Uri>> show(
    WidgetTester tester,
    List<ReleaseNotes> releases,
  ) async {
    final opened = <Uri>[];
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: ReleaseNotesView(releases: releases, onOpenLink: opened.add),
          ),
        ),
      ),
    );
    return opened;
  }

  testWidgets("renders the Markdown blocks and opens only web links", (
    tester,
  ) async {
    final opened = await show(tester, [
      (version: "1.0.0", notes: notes),
    ]);
    expect(find.textContaining("Amped 1.0.0"), findsNothing);
    expect(find.text("•"), findsNWidgets(2));
    expect(find.text("3."), findsOneWidget);
    expect(find.text("4."), findsOneWidget);
    expect(find.byType(Divider), findsOneWidget);
    expect(find.byType(Table), findsOneWidget);
    expect(find.textContaining("fenced", findRichText: true), findsOneWidget);
    expect(find.textContaining("hidden", findRichText: true), findsNothing);
    expect(find.textContaining("Ctrl", findRichText: true), findsOneWidget);

    final spans = <TextSpan>[];
    for (final text in tester.widgetList<RichText>(find.byType(RichText))) {
      text.text.visitChildren((span) {
        if (span is TextSpan) spans.add(span);
        return true;
      });
    }
    final taps = spans.where((s) => s.recognizer is TapGestureRecognizer);
    expect(taps, hasLength(1));
    (taps.single.recognizer! as TapGestureRecognizer).onTap!();
    expect(opened, [Uri.parse("https://example.com/a")]);
  });

  testWidgets("several releases are headed by their versions", (tester) async {
    await show(tester, [
      (version: "2.0.0", notes: "New"),
      (version: "1.0.0", notes: "Old"),
    ]);
    expect(find.text("Amped 2.0.0"), findsOneWidget);
    expect(find.text("Amped 1.0.0"), findsOneWidget);
    // A new list of releases is parsed again.
    await show(tester, [(version: "3.0.0", notes: "Newer")]);
    expect(find.text("Newer"), findsOneWidget);
  });

  testWidgets("an empty table draws nothing", (tester) async {
    await show(tester, [(version: "1.0.0", notes: "|a|\n|-|\n")]);
    expect(tester.takeException(), isNull);
  });

  testWidgets("text is selectable and copies a line at a time", (
    tester,
  ) async {
    await show(tester, [
      (version: "1.0.0", notes: "First\n\nSecond"),
    ]);
    final area = tester.state<SelectableRegionState>(
      find.byType(SelectableRegion),
    );
    await tester.tap(find.text("First"));
    await tester.pump(const Duration(seconds: 1));
    area.selectAll(SelectionChangedCause.toolbar);
    await tester.pumpAndSettle();
    String? text;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == "Clipboard.setData") {
          text = (call.arguments as Map)["text"] as String?;
        }
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );
    // ignore: deprecated_member_use
    area.copySelection(SelectionChangedCause.toolbar);
    await tester.pumpAndSettle();
    expect(text, allOf(contains("First"), contains("\n")));
  });
}

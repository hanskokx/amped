import "package:amped_library/amped_library.dart";
import "package:amped_library_browser/src/screens/library_view_browser.dart";
import "package:flutter/widgets.dart";
import "package:flutter_test/flutter_test.dart";

void main() {
  Widget host(Widget child) => Directionality(
    textDirection: TextDirection.ltr,
    child: SizedBox(width: 200, height: 20, child: child),
  );

  testWidgets("a bar fills as far as the work is", (tester) async {
    await tester.pumpWidget(
      host(
        const WorkBar(
          work: SourceWork(label: "x", fraction: 0.25),
          color: Color(0xff00ff00),
          child: SizedBox.expand(),
        ),
      ),
    );
    final bar = tester.widget<FractionallySizedBox>(
      find.byType(FractionallySizedBox),
    );
    expect(bar.widthFactor, 0.25);
  });

  testWidgets("work without a measure draws no bar, none draws nothing", (
    tester,
  ) async {
    await tester.pumpWidget(
      host(
        const WorkBar(
          work: SourceWork(label: "Waiting"),
          color: Color(0xff00ff00),
          child: SizedBox.expand(),
        ),
      ),
    );
    expect(find.byType(FractionallySizedBox), findsNothing);
    await tester.pumpWidget(
      host(
        const WorkBar(
          work: null,
          color: Color(0xff00ff00),
          child: SizedBox.expand(),
        ),
      ),
    );
    expect(find.byType(Stack), findsNothing);
  });

  testWidgets("a row hears about the work on its track, and only then", (
    tester,
  ) async {
    SourceWork? seen;
    Widget scope(Map<String, SourceWork> work) => host(
      RowWorkScope(
        work: work,
        child: Builder(
          builder: (context) {
            seen = RowWorkScope.of(context, "a");
            return const SizedBox();
          },
        ),
      ),
    );
    await tester.pumpWidget(scope(const {}));
    expect(seen, isNull);
    await tester.pumpWidget(scope(const {"a": SourceWork(label: "Ripping")}));
    expect(seen?.label, "Ripping");
    await tester.pumpWidget(scope(const {"b": SourceWork(label: "Ripping")}));
    expect(seen, isNull);
  });
}

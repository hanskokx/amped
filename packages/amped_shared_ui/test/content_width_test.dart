import "package:amped_shared_ui/amped_shared_ui.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";

Future<void> _pump(WidgetTester tester, double width, Widget child) async {
  tester.view
    ..physicalSize = Size(width, 800)
    ..devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(home: Scaffold(body: child)),
  );
}

void main() {
  testWidgets("ContentWidth stops at the widest a page's contents get", (
    tester,
  ) async {
    await _pump(
      tester,
      1200,
      const ContentWidth(child: SizedBox(key: Key("box"), height: 10)),
    );

    expect(tester.getSize(find.byKey(const Key("box"))).width, maxContentWidth);
    // In the middle.
    expect(tester.getCenter(find.byKey(const Key("box"))).dx, 600);
  });

  testWidgets("ContentWidth fills a narrow screen", (tester) async {
    await _pump(
      tester,
      400,
      const ContentWidth(child: SizedBox(key: Key("box"), height: 10)),
    );

    expect(tester.getSize(find.byKey(const Key("box"))).width, 400);
  });

  testWidgets("ContentWidth takes the width it is given when it is narrower", (
    tester,
  ) async {
    await _pump(
      tester,
      1200,
      const ContentWidth(
        maxWidth: 300,
        child: SizedBox(key: Key("box"), height: 10),
      ),
    );

    expect(tester.getSize(find.byKey(const Key("box"))).width, 300);
  });

  testWidgets("ContentWidthList leaves margins on a wide screen", (
    tester,
  ) async {
    EdgeInsets? seen;
    await _pump(
      tester,
      1000,
      ContentWidthList(
        padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 8),
        builder: (padding) {
          seen = padding;
          return const SizedBox();
        },
      ),
    );

    // (1000 - 640) / 2 on each side, on top of the padding given.
    expect(seen, const EdgeInsets.symmetric(vertical: 4, horizontal: 188));
  });

  testWidgets("ContentWidthList adds no margin on a narrow screen", (
    tester,
  ) async {
    EdgeInsets? seen;
    await _pump(
      tester,
      500,
      ContentWidthList(
        builder: (padding) {
          seen = padding;
          return const SizedBox();
        },
      ),
    );

    expect(seen, EdgeInsets.zero);
  });
}

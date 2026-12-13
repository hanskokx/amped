import "package:amped/src/features/preferences/screens/preferences_layout.dart";
import "package:amped_preferences/amped_preferences.dart";
import "package:flutter/foundation.dart";
import "package:flutter/gestures.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";

void main() {
  Future<void> pump(WidgetTester tester, double width, Widget page) async {
    tester.view.physicalSize = Size(width, 700);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: PreferencesLayout(
            sidebar: const SizedBox(width: 200),
            page: page,
          ),
        ),
      ),
    );
  }

  Widget longPage() => PreferencesList(
    children: [
      for (var i = 0; i < 60; i++)
        SizedBox(height: 50, child: Text("row $i", key: Key("row$i"))),
    ],
  );

  testWidgets("the layout gives a page all the room beside the sidebar", (
    tester,
  ) async {
    await pump(tester, 1800, longPage());

    expect(tester.getSize(find.byType(ListView)).width, 1800 - 201);
  });

  testWidgets("in a big window the rows are a column in the middle", (
    tester,
  ) async {
    await pump(tester, 1800, longPage());

    final row = tester.getRect(find.byKey(const Key("row0")));
    expect(row.width, maxPreferencesWidth - 24);
    const room = 1800 - 201;
    expect(row.center.dx, closeTo(201 + room / 2, 1));
  });

  testWidgets("in a small window the rows have all the room there is", (
    tester,
  ) async {
    await pump(tester, 700, longPage());

    expect(tester.getSize(find.byKey(const Key("row0"))).width, 700 - 201 - 24);
  });

  testWidgets("the scroll bar is at the window's edge", (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
    await pump(tester, 1800, longPage());
    await tester.pumpAndSettle();
    debugDefaultTargetPlatformOverride = null;

    // The list, and so its bar, runs to the right edge of the window.
    expect(tester.getTopRight(find.byType(ListView)).dx, 1800);
    expect(find.byType(Scrollbar), findsOneWidget);
  });

  testWidgets("the wheel in the margin beside the column scrolls the page", (
    tester,
  ) async {
    await pump(tester, 1800, longPage());
    final list = tester.state<ScrollableState>(find.byType(Scrollable));

    final pointer = TestPointer(1, PointerDeviceKind.mouse)
      ..hover(const Offset(400, 300));
    await tester.sendEventToBinding(pointer.scroll(const Offset(0, 200)));
    await tester.pump();

    expect(list.position.pixels, greaterThan(0));
  });
}

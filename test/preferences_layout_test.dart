import "package:amped/src/features/preferences/screens/preferences_layout.dart";
import "package:flutter/widgets.dart";
import "package:flutter_test/flutter_test.dart";

void main() {
  Widget layout() => const Directionality(
    textDirection: TextDirection.ltr,
    child: PreferencesLayout(
      sidebar: SizedBox(width: 200, child: Text("tree")),
      page: Text("page"),
    ),
  );

  testWidgets("the sidebar and the page sit side by side", (tester) async {
    await tester.pumpWidget(layout());

    expect(find.text("tree"), findsOneWidget);
    expect(find.text("page"), findsOneWidget);
  });

  testWidgets("a window made smaller than the sidebar does not overflow", (
    tester,
  ) async {
    // A new window is first as small as this, before it has its real size.
    await tester.pumpWidget(
      Center(
        child: SizedBox(width: 0.5, height: 0.5, child: layout()),
      ),
    );

    expect(tester.takeException(), isNull);
  });
}

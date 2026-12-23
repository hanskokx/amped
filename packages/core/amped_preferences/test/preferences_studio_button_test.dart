import "package:amped_preferences/amped_preferences.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";

void main() {
  testWidgets("the studio button shows its label and icon, and opens", (
    tester,
  ) async {
    var opened = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: PreferencesStudioButton(
            label: "Studio",
            icon: Icons.code,
            onPressed: () => opened++,
          ),
        ),
      ),
    );

    expect(find.byIcon(Icons.code), findsOneWidget);
    await tester.tap(find.text("Studio"));

    expect(opened, 1);
  });
}

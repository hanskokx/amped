import "package:amped_platform_ui/amped_platform_ui.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";

void main() {
  Future<(List<double>, List<double>)> tapAtQuarter(WidgetTester tester) async {
    final changes = <double>[];
    final ends = <double>[];
    await tester.pumpWidget(
      MaterialApp(
        home: PlatformLookScope(
          look: PlatformLook.drawnGlass,
          child: Scaffold(
            body: Center(
              child: SizedBox(
                width: 220,
                child: PlatformSlider(
                  value: 1,
                  max: 100,
                  onChanged: changes.add,
                  onChangeEnd: ends.add,
                ),
              ),
            ),
          ),
        ),
      ),
    );
    final box = tester.getRect(find.byType(PlatformSlider));
    // The track runs between the thumb's two resting places, 10 in from each
    // end.
    await tester.tapAt(Offset(box.left + 60, box.center.dy));
    await tester.pumpAndSettle();
    return (changes, ends);
  }

  testWidgets(
    "a click on a Mac's slider track moves the thumb there",
    (tester) async {
      final (changes, ends) = await tapAtQuarter(tester);
      expect(ends, changes);
      expect(changes, hasLength(1));
      expect(changes.single, closeTo(25, 0.5));
    },
    variant: TargetPlatformVariant.only(TargetPlatform.macOS),
  );

  testWidgets(
    "an iPhone's slider is dragged, not tapped",
    (tester) async {
      // A tap may report the value it already has.
      final (changes, ends) = await tapAtQuarter(tester);
      expect([...changes, ...ends], everyElement(1));
    },
    variant: TargetPlatformVariant.only(TargetPlatform.iOS),
  );
}

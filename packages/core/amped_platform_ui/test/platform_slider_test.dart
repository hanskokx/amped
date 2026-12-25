import "package:amped_platform_ui/amped_platform_ui.dart";
import "package:flutter_test/flutter_test.dart";
import "package:liquid_glass_widgets/liquid_glass_widgets.dart";
import "package:material_ui/material_ui.dart";

void main() {
  testWidgets("a glass slider keeps its own height in a taller box", (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: PlatformLookScope(
            look: PlatformLook.drawnGlass,
            child: Center(
              child: SizedBox(
                width: 200,
                height: 48,
                child: PlatformSlider(value: 0.5, onChanged: (_) {}),
              ),
            ),
          ),
        ),
      ),
    );

    // Its thumb is placed for this height: stretched, the track drops below it.
    final slider = tester.getRect(find.byType(GlassSlider));
    expect(slider.height, 36);
    expect(slider.center, tester.getCenter(find.byType(PlatformSlider)));
  });
}

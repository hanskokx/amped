import "dart:ui";

import "package:amped_shared_ui/src/design/color_wheel.dart";
import "package:flutter/rendering.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";

void main() {
  testWidgets("the wheel dims with the brightness without flashing back", (
    tester,
  ) async {
    // The red of the wheel's right edge, at a brightness.
    Future<int> redAt(double value) async {
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: Center(
            child: RepaintBoundary(
              child: SizedBox.square(
                dimension: 180,
                child: ColorWheel(
                  color: HSVColor.fromAHSV(1, 180, 0.2, value),
                  onChanged: (_) {},
                  label: "wheel",
                ),
              ),
            ),
          ),
        ),
      );
      final boundary = tester.renderObject<RenderRepaintBoundary>(
        find.byType(RepaintBoundary).last,
      );
      return (await tester.runAsync(() async {
        final image = await boundary.toImage();
        final bytes = (await image.toByteData())!;
        final red = bytes.getUint8((90 * image.width + 175) * 4);
        image.dispose();
        return red;
      }))!;
    }

    final full = await redAt(1);
    final almost = await redAt(0.01);
    final none = await redAt(0);
    expect(almost, lessThan(full));
    expect((none - almost).abs(), lessThan(8));
    // Dark, yet its hues can still be told apart and picked.
    expect(none, greaterThan(32));
  });

  testWidgets("a dark wheel has no bright pixels at its edge", (tester) async {
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: Center(
          child: RepaintBoundary(
            child: SizedBox.square(
              dimension: 180,
              child: ColorWheel(
                color: const HSVColor.fromAHSV(1, 0, 0, 0),
                onChanged: (_) {},
                label: "wheel",
              ),
            ),
          ),
        ),
      ),
    );
    final boundary = tester.renderObject<RenderRepaintBoundary>(
      find.byType(RepaintBoundary).last,
    );
    await tester.runAsync(() async {
      final image = await boundary.toImage();
      final bytes = (await image.toByteData(
        format: ImageByteFormat.rawStraightRgba,
      ))!;
      var brightest = 0;
      for (var y = 0; y < image.height; y++) {
        for (var x = 0; x < image.width; x++) {
          // The rim, clear of the marker in the middle.
          final from =
              (Offset(x + 0.5, y + 0.5) - const Offset(90, 90)).distance;
          if (from < 86) continue;
          final at = (y * image.width + x) * 4;
          if (bytes.getUint8(at + 3) < 16) continue;
          for (var channel = 0; channel < 3; channel++) {
            final level = bytes.getUint8(at + channel);
            if (level > brightest) brightest = level;
          }
        }
      }
      image.dispose();
      expect(brightest, lessThan(80));
    });
  });
}

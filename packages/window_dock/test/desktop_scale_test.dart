import "dart:ui";

import "package:flutter/widgets.dart";
import "package:flutter_test/flutter_test.dart";
import "package:window_dock/window_dock.dart";

void main() {
  test("the factor is the resolution over 96, to the nearest quarter", () {
    expect(DesktopScale.fromDpi(96), 1);
    expect(DesktopScale.fromDpi(120), 1.25);
    expect(DesktopScale.fromDpi(144), 1.5);
    expect(DesktopScale.fromDpi(168), 1.75);
    // A little off 96 is not a scale to blur the skin for.
    expect(DesktopScale.fromDpi(100), 1);
    // Unset, or smaller than unscaled.
    expect(DesktopScale.fromDpi(-1), 1);
    expect(DesktopScale.fromDpi(72), 1);
    expect(DesktopScale.fromDpi(960), 4);
  });

  test("windows docked edge to edge stay touching on half pixels", () {
    // 116 logical pixels are 174 pixels at 150%. The top of the upper window
    // is a half pixel, reached with a little error either way.
    for (final top in [283.0, 283.00000000001, 282.99999999999, -283.0]) {
      expect(
        DesktopScale.pixel((top + 116) * 1.5) - DesktopScale.pixel(top * 1.5),
        174,
        reason: "$top",
      );
    }
  });

  testWidgets("a scaled view has fewer logical pixels, each larger", (
    tester,
  ) async {
    tester.view
      ..physicalSize = const Size(1200, 900)
      ..devicePixelRatio = 2;
    addTearDown(tester.view.reset);

    final configuration = DesktopScale.viewConfiguration(tester.view, 1.5);

    expect(configuration.devicePixelRatio, 3);
    expect(configuration.logicalConstraints.biggest, const Size(400, 300));
    expect(configuration.physicalConstraints.biggest, const Size(1200, 900));

    late MediaQueryData data;
    await tester.pumpWidget(
      DesktopScaledMedia(
        scale: 1.5,
        child: Builder(
          builder: (context) {
            data = MediaQuery.of(context);
            return const SizedBox();
          },
        ),
      ),
    );
    expect(data.size, const Size(400, 300));
    expect(data.devicePixelRatio, 3);
  });

  test("pointer positions and distances are divided by the scale", () {
    final scaled = DesktopScale.scalePointers(
      const PointerDataPacket(
        data: [
          PointerData(
            viewId: 3,
            change: PointerChange.move,
            kind: PointerDeviceKind.mouse,
            physicalX: 300,
            physicalY: 150,
            physicalDeltaX: 30,
            scrollDeltaY: 60,
            panDeltaY: 15,
            buttons: 1,
            scale: 2,
          ),
        ],
      ),
      1.5,
    ).data.single;

    expect(scaled.physicalX, 200);
    expect(scaled.physicalY, 100);
    expect(scaled.physicalDeltaX, 20);
    expect(scaled.scrollDeltaY, 40);
    expect(scaled.panDeltaY, 10);
    expect(scaled.viewId, 3);
    expect(scaled.change, PointerChange.move);
    expect(scaled.buttons, 1);
    // A pinch's factor is not a distance.
    expect(scaled.scale, 2);
  });
}

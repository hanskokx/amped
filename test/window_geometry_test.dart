import "package:amped/src/app/window_geometry.dart";
import "package:flutter/painting.dart";
import "package:flutter_test/flutter_test.dart";

void main() {
  const size = Size(200, 100);

  test("a window with no shape has no transparent margins", () {
    expect(WindowGeometry.transparentEdges(null, size, 1), EdgeInsets.zero);
    expect(WindowGeometry.transparentEdges(const [], size, 1), EdgeInsets.zero);
    expect(
      WindowGeometry.transparentEdges(
        const [
          [Offset(0, 0), Offset(200, 0), Offset(200, 100), Offset(0, 100)],
        ],
        size,
        1,
      ),
      EdgeInsets.zero,
    );
  });

  test("a shape that leaves a margin empty gives it, in screen pixels", () {
    const region = [
      [Offset(10, 4), Offset(180, 4), Offset(180, 90), Offset(10, 90)],
    ];

    expect(
      WindowGeometry.transparentEdges(region, size, 1),
      const EdgeInsets.fromLTRB(10, 4, 20, 10),
    );
    expect(
      WindowGeometry.transparentEdges(region, size, 2),
      const EdgeInsets.fromLTRB(20, 8, 40, 20),
    );
  });

  test("a shape that reaches past the window has no negative margin", () {
    const region = [
      [Offset(-5, -5), Offset(210, -5), Offset(210, 110), Offset(-5, 110)],
    ];

    expect(WindowGeometry.transparentEdges(region, size, 1), EdgeInsets.zero);
  });
}

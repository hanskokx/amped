import "dart:ui";

import "package:amped/src/app/skin_scaling.dart";
import "package:flutter_test/flutter_test.dart";

void main() {
  test("a skin is enlarged as a picture only on whole pixel ratios", () {
    expect(skinFilterQuality(1), FilterQuality.none);
    expect(skinFilterQuality(2), FilterQuality.none);
    expect(skinFilterQuality(3), FilterQuality.none);
    expect(skinFilterQuality(1.25), isNull);
    expect(skinFilterQuality(1.5), isNull);
    expect(skinFilterQuality(2.5), isNull);
  });
}

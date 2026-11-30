import "package:amped_vis/amped_vis.dart";
import "package:flutter_test/flutter_test.dart";

void main() {
  test("a picture within 1080p keeps its size", () {
    expect(limitVisSize(640, 480), (640, 480));
    expect(limitVisSize(1920, 1080), (1920, 1080));
    expect(limitVisSize(1080, 1920), (1080, 1920));
  });

  test("a larger picture is brought within 1080p in the same shape", () {
    expect(limitVisSize(3840, 2160), (1920, 1080));
    expect(limitVisSize(2560, 1440), (1920, 1080));
    expect(limitVisSize(2160, 3840), (1080, 1920));
    // Wider than 16:9, so the long side decides.
    expect(limitVisSize(3440, 1440), (1920, 804));
    // Taller, so the short side does.
    expect(limitVisSize(1728, 1117), (1671, 1080));
    expect(limitVisSize(1280, 1280), (1080, 1080));
  });
}

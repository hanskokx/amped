import "package:amped/src/app/video_window.dart";
import "package:amped_classic_skin/amped_classic_skin.dart"
    show videoWindowInsets;
import "package:amped_skin/amped_skin.dart";
import "package:flutter/painting.dart";
import "package:flutter_test/flutter_test.dart";

void main() {
  const frame = videoWindowInsets;
  const picture = Size(320, 240);

  test("the Video window takes the picture's shape at the dragged width", () {
    final width = 320 + frame.horizontal;

    final size = VideoWindow.fitToPicture(
      SkinWindow.video,
      Size(width, 10),
      picture,
    );

    expect(size, Size(width, 240 + frame.vertical));
  });

  test("a wider window grows taller in step with the picture", () {
    final size = VideoWindow.fitToPicture(
      SkinWindow.video,
      Size(640 + frame.horizontal, 10),
      picture,
    )!;

    expect(size.height, 480 + frame.vertical);
  });

  test("other windows, no picture and an empty picture keep their size", () {
    const size = Size(400, 300);

    expect(VideoWindow.fitToPicture(SkinWindow.main, size, picture), isNull);
    expect(VideoWindow.fitToPicture(SkinWindow.video, size, null), isNull);
    expect(
      VideoWindow.fitToPicture(SkinWindow.video, size, Size.zero),
      isNull,
    );
  });
}

import "package:test/test.dart";
import "package:webos_video/webos_video.dart";

void main() {
  test("a file with no picture size has no picture", () {
    const info = VideoInfo(length: Duration.zero, hasSound: true);
    expect(info.hasPicture, isFalse);
  });

  test("a file with a picture size has one", () {
    const info = VideoInfo(
      length: Duration(seconds: 1),
      hasSound: false,
      width: 1280,
      height: 720,
      pictureWidth: 640,
      pictureHeight: 360,
    );
    expect(info.hasPicture, isTrue);
  });
}

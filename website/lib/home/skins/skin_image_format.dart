import "package:amped_website/common/components/chips.dart";

/// The kinds of picture a classic-style skin can be drawn in.
enum SkinImageFormat implements ChipLabel {
  png(".png"),
  jpg(".jpg"),
  jpeg(".jpeg"),
  gif(".gif"),
  bmp(".bmp");

  const SkinImageFormat(this.label);

  @override
  final String label;
}

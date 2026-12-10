import "package:amped_website/common/components/chips.dart";

/// The playlist links an internet radio station is added with.
enum StreamPlaylist implements ChipLabel {
  pls(".pls"),
  m3u(".m3u"),
  m3u8(".m3u8");

  const StreamPlaylist(this.label);

  @override
  final String label;
}

import "dart:ui" as ui;

import "package:flutter/widgets.dart";

/// What the Album Art window shows: the [cover]; for what has none, the
/// skin's own [skinPicture], or else the app's. Nothing stands in while the
/// cover is read, or the stand-in would flash between tracks.
class AlbumArtPicture extends StatelessWidget {
  const AlbumArtPicture({
    required this.cover,
    required this.skinPicture,
    required this.loading,
    required this.fit,
    super.key,
  });

  final ui.Image? cover, skinPicture;
  final bool loading;
  final BoxFit fit;

  @override
  Widget build(BuildContext context) {
    final picture = cover ?? (loading ? null : skinPicture);
    return picture != null || loading
        ? RawImage(
            image: picture,
            fit: fit,
            filterQuality: FilterQuality.medium,
          )
        : Image.asset(
            "assets/icons/fallback_cover.png",
            fit: fit,
            filterQuality: FilterQuality.medium,
          );
  }
}

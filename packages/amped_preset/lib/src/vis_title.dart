import "dart:math";
import "dart:typed_data";

import "package:amped_vis_api/amped_vis_api.dart";

/// How a module wants the title line over its picture to look. Positions and
/// sizes are relative to the picture, so they hold at any size it is shown at.
class VisTitleStyle {
  const VisTitleStyle({
    this.x = 0.5,
    this.y = 1,
    this.align = 0,
    this.size = 0.035,
    this.color = 0xffffff,
    this.alpha = 1,
  });

  /// The point the line is placed at, as parts of the picture's width from
  /// the left and of its height from the top. The line's middle is at [y].
  /// The host keeps the whole line inside the picture.
  final double x;
  final double y;

  /// Which part of the line is at [x]: -1 its left end, 0 its middle, 1 its
  /// right end.
  final double align;

  /// The size of the text, as a part of the picture's shorter side.
  final double size;

  /// The text's color, `0xRRGGBB`.
  final int color;

  /// The opacity the host draws the line with, 0 to 1. At 0 the module may
  /// still be melting the line into its picture.
  final double alpha;

  @override
  bool operator ==(Object other) =>
      other is VisTitleStyle &&
      other.x == x &&
      other.y == y &&
      other.align == align &&
      other.size == size &&
      other.color == color &&
      other.alpha == alpha;

  @override
  int get hashCode => Object.hash(x, y, align, size, color, alpha);
}

/// Where the top left corner of a title line of [width] by [height] goes in a
/// picture of [pictureWidth] by [pictureHeight]: as [style] asks, but held
/// [margin] inside the sides, and half that inside the top and bottom.
(double, double) visTitlePlace(
  VisTitleStyle style, {
  required double pictureWidth,
  required double pictureHeight,
  required double width,
  required double height,
  required double margin,
}) {
  double held(double at, double low, double high) =>
      high < low ? (low + high) / 2 : min(max(at, low), high);
  return (
    held(
      style.x * pictureWidth - width * (style.align + 1) / 2,
      margin,
      pictureWidth - margin - width,
    ),
    held(
      style.y * pictureHeight - height / 2,
      margin / 2,
      pictureHeight - margin / 2 - height,
    ),
  );
}

/// The shape of a title's letters, at the size of a module's picture. A
/// module's isolate can't draw text, so the host does, for the module to melt
/// into its picture.
class VisTitleMask {
  const VisTitleMask({
    required this.title,
    required this.alpha,
    required this.width,
    required this.height,
    required this.margin,
  });

  /// The text it is the shape of.
  final String title;

  /// How much of each pixel the letters cover, 0 to 255, row by row.
  final Uint8List alpha;
  final int width;
  final int height;

  /// What [visTitlePlace] holds it inside the picture by, in pixels.
  final double margin;
}

/// A module with a title line that the user can turn on and off, in a style
/// of its own. The line shows when a song starts, then melts into the
/// picture. A [VisSurface] carries only its text, which the host draws over
/// the picture with [titleStyle].
abstract class VisTitledModule extends VisModule {
  /// How long the title shows when a song starts, and how long it then takes
  /// to melt into the picture, in seconds.
  static const double titleHold = 2;
  static const double titleMelt = 3;

  /// The user's switch. Off, there is no title. It is part of the plug-in's
  /// configuration, but not one of its [settings]: the host shows it in its
  /// own words.
  bool get showTitle;
  set showTitle(bool value);

  /// How long ago the playing song started, in seconds, as the host knows it
  /// before each frame. Infinite when no song is.
  double titleAge = double.infinity;

  /// The latest shape of the title's letters the host has made.
  VisTitleMask? titleMask;

  /// The look of the title of the latest frame drawn.
  VisTitleStyle get titleStyle;
}

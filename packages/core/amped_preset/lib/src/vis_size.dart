import "dart:math";

/// The longest and the shortest side of the largest picture a visualization
/// draws: 1080p, whichever way up.
const int visMaxLongSide = 1920;
const int visMaxShortSide = 1080;

/// A picture of [width] by [height] pixels brought within 1080p, keeping its
/// shape. A smaller one is left as it is.
(int, int) limitVisSize(int width, int height) {
  final long = max(width, height), short = min(width, height);
  if (long <= visMaxLongSide && short <= visMaxShortSide) {
    return (width, height);
  }
  final scale = min(visMaxLongSide / long, visMaxShortSide / short);
  return (max(1, (width * scale).round()), max(1, (height * scale).round()));
}

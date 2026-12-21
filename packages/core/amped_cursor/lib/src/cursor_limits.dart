/// What the readers accept; anything beyond is refused as too large before
/// memory is spent on it.
abstract final class CursorLimits {
  /// The widest or tallest image: the largest size a cursor file can carry.
  static const int maxDimension = 256;

  /// The most images (sizes) in one frame.
  static const int maxImagesPerFrame = 32;

  /// The most distinct frames in an animated cursor.
  static const int maxFrames = 512;

  /// The most steps (frame shown, with its time) in an animated cursor.
  static const int maxSteps = 4096;

  /// The most pixels decoded across one file.
  static const int maxTotalPixels = 16 * 1024 * 1024;

  /// The largest file read, in bytes.
  static const int maxFileBytes = 32 * 1024 * 1024;
}

/// Counts the pixels a read has decoded so far, against
/// [CursorLimits.maxTotalPixels].
class PixelBudget {
  int _left = CursorLimits.maxTotalPixels;

  /// Takes [pixels] from the budget; false when it is spent.
  bool take(int pixels) {
    if (pixels > _left) return false;
    _left -= pixels;
    return true;
  }
}

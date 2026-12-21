import "dart:typed_data";

import "cursor_limits.dart";

bool _sameBytes(Uint8List a, Uint8List b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}

/// One bitmap of a cursor at one size: straight (not premultiplied) RGBA,
/// four bytes a pixel, rows top to bottom, and the pixel that is the pointer's
/// position (the hotspot).
class CursorImage {
  CursorImage({
    required this.width,
    required this.height,
    required this.rgba,
    this.hotspotX = 0,
    this.hotspotY = 0,
  }) {
    if (width < 1 ||
        height < 1 ||
        width > CursorLimits.maxDimension ||
        height > CursorLimits.maxDimension) {
      throw RangeError("A cursor image is 1 to 256 pixels each way.");
    }
    if (rgba.length != width * height * 4) {
      throw ArgumentError.value(rgba.length, "rgba", "Not width*height*4.");
    }
    if (hotspotX < 0 ||
        hotspotY < 0 ||
        hotspotX >= width ||
        hotspotY >= height) {
      throw RangeError("The hotspot lies outside the image.");
    }
  }

  /// A fully transparent image.
  factory CursorImage.blank(
    int width,
    int height, {
    int hotspotX = 0,
    int hotspotY = 0,
  }) => CursorImage(
    width: width,
    height: height,
    rgba: Uint8List(width * height * 4),
    hotspotX: hotspotX,
    hotspotY: hotspotY,
  );

  final int width;
  final int height;

  /// RGBA bytes, row by row from the top.
  final Uint8List rgba;

  /// The pointer's column in the image, from 0.
  final int hotspotX;

  /// The pointer's row in the image, from 0.
  final int hotspotY;

  /// A copy with another hotspot.
  CursorImage withHotspot(int x, int y) => CursorImage(
    width: width,
    height: height,
    rgba: rgba,
    hotspotX: x,
    hotspotY: y,
  );

  @override
  bool operator ==(Object other) =>
      other is CursorImage &&
      other.width == width &&
      other.height == height &&
      other.hotspotX == hotspotX &&
      other.hotspotY == hotspotY &&
      _sameBytes(other.rgba, rgba);

  @override
  int get hashCode => Object.hash(
    width,
    height,
    hotspotX,
    hotspotY,
    rgba.length,
    rgba.isEmpty ? 0 : Object.hashAll(rgba.take(64)),
  );

  @override
  String toString() => "CursorImage(${width}x$height @ $hotspotX,$hotspotY)";
}

/// One picture of a cursor, in one or more sizes. A `.cur` file is one frame;
/// an animated cursor is a list of them.
class CursorFrame {
  CursorFrame(List<CursorImage> images) : images = List.unmodifiable(images) {
    if (images.isEmpty || images.length > CursorLimits.maxImagesPerFrame) {
      throw RangeError("A frame holds 1 to 32 images.");
    }
  }

  /// A frame of a single size.
  CursorFrame.single(CursorImage image) : this([image]);

  final List<CursorImage> images;

  /// The image with the most pixels.
  CursorImage get largest => images.reduce(
    (a, b) => b.width * b.height > a.width * a.height ? b : a,
  );

  /// The image closest to [width] by width, the first on a tie.
  CursorImage closestTo(int width) {
    var best = images.first;
    for (final image in images) {
      if ((image.width - width).abs() < (best.width - width).abs()) {
        best = image;
      }
    }
    return best;
  }

  @override
  bool operator ==(Object other) {
    if (other is! CursorFrame || other.images.length != images.length) {
      return false;
    }
    for (var i = 0; i < images.length; i++) {
      if (other.images[i] != images[i]) return false;
    }
    return true;
  }

  @override
  int get hashCode => Object.hashAll(images);
}

/// The time of [jiffies] jiffies (1/60 s each).
Duration jiffiesToDuration(int jiffies) =>
    Duration(microseconds: jiffies * 1000000 ~/ 60);

/// One step of an animation: which frame shows, and for how many jiffies.
class CursorStep {
  const CursorStep(this.frame, this.jiffies);

  /// An index into [AnimatedCursor.frames].
  final int frame;

  /// How long the frame shows, in jiffies (1/60 s).
  final int jiffies;

  Duration get duration => jiffiesToDuration(jiffies);

  @override
  bool operator ==(Object other) =>
      other is CursorStep && other.frame == frame && other.jiffies == jiffies;

  @override
  int get hashCode => Object.hash(frame, jiffies);
}

/// An animated cursor: frames, and the steps that play them. A frame may
/// appear in several steps, each with its own time.
class AnimatedCursor {
  AnimatedCursor({
    required List<CursorFrame> frames,
    required List<CursorStep> steps,
    this.title,
    this.author,
  }) : frames = List.unmodifiable(frames),
       steps = List.unmodifiable(steps) {
    if (frames.isEmpty || frames.length > CursorLimits.maxFrames) {
      throw RangeError("An animation has 1 to 512 frames.");
    }
    if (steps.isEmpty || steps.length > CursorLimits.maxSteps) {
      throw RangeError("An animation has 1 to 4096 steps.");
    }
    for (final step in steps) {
      if (step.frame < 0 || step.frame >= frames.length) {
        throw RangeError("A step names a frame that does not exist.");
      }
      if (step.jiffies < 0 || step.jiffies > 0xFFFFFFFF) {
        throw RangeError("A step's time is out of range.");
      }
    }
  }

  /// Every frame shown once, in order, for [jiffies] each.
  factory AnimatedCursor.uniform(
    List<CursorFrame> frames, {
    int jiffies = 6,
    String? title,
    String? author,
  }) => AnimatedCursor(
    frames: frames,
    steps: [for (var i = 0; i < frames.length; i++) CursorStep(i, jiffies)],
    title: title,
    author: author,
  );

  final List<CursorFrame> frames;
  final List<CursorStep> steps;

  /// The name in the file's info, if any.
  final String? title;

  /// The author in the file's info, if any.
  final String? author;

  /// The whole loop, in jiffies.
  int get totalJiffies => steps.fold(0, (sum, step) => sum + step.jiffies);

  /// Whether the steps are the frames in order, once each.
  bool get isInOrder {
    if (steps.length != frames.length) return false;
    for (var i = 0; i < steps.length; i++) {
      if (steps[i].frame != i) return false;
    }
    return true;
  }

  @override
  bool operator ==(Object other) {
    if (other is! AnimatedCursor ||
        other.title != title ||
        other.author != author ||
        other.frames.length != frames.length ||
        other.steps.length != steps.length) {
      return false;
    }
    for (var i = 0; i < frames.length; i++) {
      if (other.frames[i] != frames[i]) return false;
    }
    for (var i = 0; i < steps.length; i++) {
      if (other.steps[i] != steps[i]) return false;
    }
    return true;
  }

  @override
  int get hashCode => Object.hash(
    title,
    author,
    Object.hashAll(frames),
    Object.hashAll(steps),
  );
}

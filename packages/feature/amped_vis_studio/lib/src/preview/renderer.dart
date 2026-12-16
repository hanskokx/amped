import "dart:typed_data";

import "package:amped_preset/amped_preset.dart";

import "renderer_factory_stub.dart"
    if (dart.library.io) "renderer_factory_io.dart"
    as platform;
import "renderer_inline.dart";

/// What one frame is drawn from.
class FrameRequest {
  const FrameRequest({
    required this.time,
    required this.left,
    required this.right,
    required this.width,
    required this.height,
    required this.title,
    required this.position,
    required this.length,
    required this.titleAge,
    this.mask,
  });

  /// The preview's own time, in seconds.
  final double time;

  /// The latest samples of each channel.
  final Float32List left;
  final Float32List right;
  final int width;
  final int height;
  final String title;
  final int position;
  final int length;

  /// How long the title has been showing, in seconds.
  final double titleAge;

  /// The shape of the title's letters, when it changed.
  final VisTitleMask? mask;
}

/// A frame as it was drawn.
class RenderedFrame {
  const RenderedFrame({
    required this.pixels,
    required this.width,
    required this.height,
    required this.title,
    required this.style,
    required this.overBudget,
    required this.milliseconds,
  });

  /// RGBA bytes, [width] by [height].
  final Uint8List pixels;
  final int width;
  final int height;
  final String? title;
  final VisTitleStyle style;

  /// Whether the drawing limit cut the frame short.
  final bool overBudget;

  /// How long it took, in milliseconds.
  final double milliseconds;
}

/// Why a preset couldn't be run.
class RenderFailure implements Exception {
  const RenderFailure(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Runs a preset and draws its frames, one at a time.
abstract interface class PreviewRenderer {
  /// A renderer that works off the thread of the interface where it can, and
  /// on it where it can't.
  factory PreviewRenderer.create() =>
      platform.createRenderer() ?? InlinePreviewRenderer();

  /// Starts [source] anew, with the settings of [config] (JSON values).
  /// Throws a [RenderFailure].
  Future<void> load(String source, Object? config);

  /// Draws a frame. Throws a [RenderFailure].
  Future<RenderedFrame> frame(FrameRequest request);

  /// Stops what is running, if it can be stopped. A new [load] follows.
  void abandon();

  void dispose();
}

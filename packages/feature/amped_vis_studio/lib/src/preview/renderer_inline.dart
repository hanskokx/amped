import "dart:async";

import "package:amped_preset/amped_preset.dart";

import "renderer.dart";

class _Context implements VisContext {
  @override
  String title = "";

  @override
  int positionSeconds = 0;

  @override
  int lengthSeconds = 0;
}

/// Draws on the thread of the interface: the engine is plain Dart, and a
/// frame takes milliseconds.
class InlinePreviewRenderer implements PreviewRenderer {
  final _Context _context = _Context();
  PresetVisPlugin? _plugin;
  VisSurface? _surface;

  /// The preview's own time, which stops when it is paused.
  Duration _now = Duration.zero;

  @override
  Future<void> load(String source, Object? config) async {
    _plugin = null;
    try {
      final loaded = PresetVisPlugin(
        "studio",
        Preset.parse(source),
        clock: () => _now,
      )..loadConfig(config);
      if (!loaded.modules.single.init(_context)) {
        throw const RenderFailure("The preset did not start.");
      }
      _plugin = loaded;
    } on RenderFailure {
      rethrow;
    } on Object catch (error) {
      throw RenderFailure("$error");
    }
  }

  @override
  Future<RenderedFrame> frame(FrameRequest request) async {
    final running = _plugin;
    if (running == null) throw const RenderFailure("The preset isn't running.");
    try {
      final watch = Stopwatch()..start();
      _now = Duration(microseconds: (request.time * 1e6).round());
      _context
        ..title = request.title
        ..positionSeconds = request.position
        ..lengthSeconds = request.length;
      final module = running.modules.single as VisTitledModule;
      module.titleAge = request.titleAge;
      if (request.mask case final mask?) module.titleMask = mask;
      var target = _surface;
      if (target == null ||
          target.width != request.width ||
          target.height != request.height) {
        target = _surface = VisSurface(request.width, request.height);
      }
      module.render(VisFrame.analyze(request.left, request.right), target);
      return RenderedFrame(
        // A copy to keep: the surface is drawn on again.
        pixels: target.pixels.buffer.asUint8List().sublist(0),
        width: target.width,
        height: target.height,
        title: target.title,
        style: module.titleStyle,
        overBudget: running.overBudget,
        milliseconds: watch.elapsedMicroseconds / 1000,
      );
    } on Object catch (error) {
      _plugin = null;
      throw RenderFailure("$error");
    }
  }

  @override
  void abandon() => _plugin = null;

  @override
  void dispose() => _plugin = null;
}

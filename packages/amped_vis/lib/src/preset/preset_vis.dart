import "dart:math";
import "dart:typed_data";

import "package:amped_vis_api/amped_vis_api.dart";

import "../vis_worker.dart";
import "preset.dart";
import "preset_canvas.dart";

/// Builds the plug-in of the preset [source] in a [VisWorker]'s isolate. A
/// function of its own, so that the closure holds only the two strings and
/// can be sent there.
VisPluginFactory presetPluginFactory(String id, String source) =>
    () => [PresetVisPlugin.parse(id, source)];

/// A preset as a visualization plug-in of one module. Its configuration is
/// the values of its controls.
class PresetVisPlugin implements VisPlugin {
  PresetVisPlugin(this.id, this.preset, {Duration Function()? clock})
    : _module = _PresetModule(preset, clock);

  /// Compiles [source], or throws a `PresetError`.
  factory PresetVisPlugin.parse(String id, String source) =>
      PresetVisPlugin(id, Preset.parse(source));

  @override
  final String id;
  final Preset preset;
  final _PresetModule _module;

  /// To run this plug-in in a [VisWorker].
  VisPluginFactory get factory => presetPluginFactory(id, preset.source);

  @override
  String get description => preset.name;

  @override
  late final List<VisModule> modules = [_module];

  @override
  Object? saveConfig() => {
    for (var i = 0; i < preset.controls.length; i++)
      preset.controls[i].id: _module.controls[i],
  };

  @override
  void loadConfig(Object? config) {
    if (config is! Map) return;
    for (var i = 0; i < preset.controls.length; i++) {
      final control = preset.controls[i];
      final value = config[control.id];
      _module.controls[i] = value is int && control.accepts(value)
          ? value
          : control.initial;
    }
  }
}

class _PresetModule implements VisModule {
  _PresetModule(this.preset, this._clock)
    : controls = [for (final control in preset.controls) control.initial];

  final Preset preset;

  /// The time since some start, for tests; a stopwatch when null.
  final Duration Function()? _clock;
  final Stopwatch _stopwatch = Stopwatch();

  /// The values of the preset's controls.
  final List<int> controls;

  final PresetCanvas canvas = PresetCanvas();

  VisContext? _context;
  Duration? _last;
  double _time = 0;
  int _frame = 0;

  /// For each shape, the values its kept variables hold, point by point.
  late final List<Float64List> _kept = [
    for (final shape in preset.shapes)
      Float64List(shape.points * shape.kept.length),
  ];

  /// The `[palette]`'s colors, as pixels.
  late final Uint32List _palette = Uint32List(Preset.paletteSize);

  /// The part of `dim` too small for a whole step yet.
  double _dim = 0;

  /// For each corner of the warp's grid, where its color comes from.
  Float64List? _map;

  @override
  String get description => preset.name;

  @override
  int get spectrumChannels => 2;

  @override
  int get waveformChannels => 2;

  @override
  Duration get delay => const Duration(milliseconds: 16);

  @override
  bool get fullscreen => false;

  @override
  (int, int)? get resolution => null;

  @override
  List<VisSetting> get settings => [
    for (final (i, control) in preset.controls.indexed)
      switch (control.kind) {
        PresetControlKind.slider => VisSliderSetting(
          control.label,
          min: control.min,
          max: control.max,
          minLabel: "${control.min}",
          maxLabel: "${control.max}",
          value: () => controls[i],
          onChanged: (value) => controls[i] = value,
        ),
        PresetControlKind.toggle => VisToggleSetting(
          control.label,
          value: () => controls[i] != 0,
          onChanged: (value) => controls[i] = value ? 1 : 0,
        ),
        PresetControlKind.choice => VisChoiceSetting(
          control.label,
          options: control.options,
          value: () => controls[i],
          onChanged: (value) => controls[i] = value,
        ),
        PresetControlKind.color => VisColorsSetting(
          control.label,
          colors: () => [controls[i]],
          onChanged: (_, color) => controls[i] = color,
          onDefaults: () => controls[i] = control.initial,
        ),
      },
  ];

  @override
  bool init(VisContext context) {
    _context = context;
    _last = null;
    _time = 0;
    _frame = 0;
    _stopwatch
      ..reset()
      ..start();
    final memory = preset.memory;
    memory.values.fillRange(0, memory.values.length, 0);
    memory.audio.reset();
    for (var i = 0; i < controls.length; i++) {
      memory.values[preset.controlSlots[i]] = controls[i].toDouble();
    }
    canvas.reset();
    _dim = 0;
    for (final values in _kept) {
      values.fillRange(0, values.length, 0);
    }
    return true;
  }

  @override
  void quit() {
    _stopwatch.stop();
    _context = null;
    _map = null;
    canvas.reset();
  }

  static final int _timeSlot = PresetSlots.of("time");
  static final int _dtSlot = PresetSlots.of("dt");
  static final int _frameSlot = PresetSlots.of("frame");
  static final int _positionSlot = PresetSlots.of("position");
  static final int _lengthSlot = PresetSlots.of("length");
  static final int _xmaxSlot = PresetSlots.of("xmax");
  static final int _ymaxSlot = PresetSlots.of("ymax");
  static final int _pixelSlot = PresetSlots.of("pixel");
  static final int _bassSlot = PresetSlots.of("bass");
  static final int _midSlot = PresetSlots.of("mid");
  static final int _trebleSlot = PresetSlots.of("treble");
  static final int _bassRelativeSlot = PresetSlots.of("bass_rel");
  static final int _midRelativeSlot = PresetSlots.of("mid_rel");
  static final int _trebleRelativeSlot = PresetSlots.of("treble_rel");
  static final int _beatSlot = PresetSlots.of("beat");
  static final int _piSlot = PresetSlots.of("pi");
  static final int _tauSlot = PresetSlots.of("tau");
  static final int _backgroundSlot = PresetSlots.of("background");
  static final int _fadeSlot = PresetSlots.of("fade");
  static final int _dimSlot = PresetSlots.of("dim");

  @override
  bool render(VisFrame frame, VisSurface surface) {
    final width = surface.width, height = surface.height;
    final now = _clock?.call() ?? _stopwatch.elapsed;
    final last = _last;
    _last = now;
    final elapsed = last == null
        ? 0.0
        : (now - last).inMicroseconds / Duration.microsecondsPerSecond;
    _time += elapsed;
    final dt = last == null ? 1 / 60 : min(elapsed, 0.1);

    final memory = preset.memory;
    final values = memory.values;
    final shortest = min(width, height);
    final pixel = 2 / shortest;
    final xmax = width / shortest, ymax = height / shortest;
    values[_xmaxSlot] = xmax;
    values[_ymaxSlot] = ymax;
    values[_pixelSlot] = pixel;
    values[_piSlot] = pi;
    values[_tauSlot] = 2 * pi;
    values[_positionSlot] = (_context?.positionSeconds ?? 0).toDouble();
    values[_lengthSlot] = (_context?.lengthSeconds ?? 0).toDouble();

    // `[init]` sees silence and no time passed.
    if (_frame == 0) preset.init?.run(memory);

    final audio = memory.audio..update(frame, dt);
    values[_timeSlot] = _time;
    values[_dtSlot] = dt;
    values[_frameSlot] = _frame.toDouble();
    values[_bassSlot] = audio.bass.level;
    values[_midSlot] = audio.mid.level;
    values[_trebleSlot] = audio.treble.level;
    values[_bassRelativeSlot] = audio.bass.relative;
    values[_midRelativeSlot] = audio.mid.relative;
    values[_trebleRelativeSlot] = audio.treble.relative;
    values[_beatSlot] = audio.beat ? 1 : 0;
    _frame++;

    var background = 0;
    var fade = 0.0;
    var dim = 0.0;
    final frameBlock = preset.frame;
    if (frameBlock != null) {
      frameBlock.run(memory);
      background = values[_backgroundSlot].toInt();
      fade = values[_fadeSlot].clamp(0.0, 1.0);
      dim = values[_dimSlot].clamp(0.0, 1.0);
    }

    canvas.begin(surface.pixels, width, height);
    if (fade <= 0) {
      canvas.clear(background);
    } else {
      final keep = fade >= 1 ? 1.0 : pow(fade, dt * 60).toDouble();
      _dim += dim * 255 * dt * 60;
      final step = _dim.floor();
      _dim -= step;
      final warp = preset.warp;
      canvas.feedback(
        background,
        keep,
        step: step,
        map: warp == null ? null : _runWarp(warp, xmax, ymax, pixel),
        columns: warp?.columns ?? 0,
        rows: warp?.rows ?? 0,
      );
    }

    // The shapes with a trail make the picture the next frame starts from;
    // the palette colors it, and the other shapes go on top.
    _drawShapes(true, xmax, ymax, pixel);
    canvas.keepPicture();
    final palette = preset.palette;
    if (palette != null) {
      final iSlot = PresetSlots.of("i"), colorSlot = PresetSlots.of("color");
      for (var entry = 0; entry < _palette.length; entry++) {
        values[iSlot] = entry / (_palette.length - 1);
        palette.run(memory);
        _palette[entry] = PresetCanvas.pixelOf(values[colorSlot].toInt());
      }
      canvas.applyPalette(_palette);
    }
    _drawShapes(false, xmax, ymax, pixel);
    surface
      ..title = preset.showTitle ? _songTitle() : null
      ..titleOpaque = false;
    return true;
  }

  String? _songTitle() {
    final context = _context;
    if (context == null || context.title.isEmpty) return null;
    String time(int s) => "${s ~/ 60}:${(s % 60).toString().padLeft(2, "0")}";
    final position = context.positionSeconds;
    return position > 0
        ? "${context.title} [${time(position)} / "
              "${time(context.lengthSeconds)}]"
        : context.title;
  }

  void _drawShapes(bool trail, double xmax, double ymax, double pixel) {
    for (final (index, shape) in preset.shapes.indexed) {
      if (shape.trail != trail) continue;
      _draw(shape, _kept[index], xmax, ymax, pixel);
    }
  }

  /// Runs the warp at each corner of its grid.
  Float64List _runWarp(
    PresetWarp warp,
    double xmax,
    double ymax,
    double pixel,
  ) {
    final length = (warp.columns + 1) * (warp.rows + 1) * 2;
    var map = _map;
    if (map == null || map.length != length) {
      map = _map = Float64List(length);
    }
    final memory = preset.memory;
    final values = memory.values;
    final xSlot = PresetSlots.of("warp.x"), ySlot = PresetSlots.of("warp.y");
    final radSlot = PresetSlots.of("rad"), angSlot = PresetSlots.of("ang");
    final sxSlot = PresetSlots.of("sx"), sySlot = PresetSlots.of("sy");
    var at = 0;
    for (var row = 0; row <= warp.rows; row++) {
      final y = ymax - 2 * ymax * row / warp.rows;
      for (var column = 0; column <= warp.columns; column++) {
        final x = -xmax + 2 * xmax * column / warp.columns;
        values[xSlot] = x;
        values[ySlot] = y;
        values[radSlot] = sqrt(x * x + y * y);
        values[angSlot] = atan2(y, x);
        values[sxSlot] = x;
        values[sySlot] = y;
        warp.block.run(memory);
        // To pixels, held near the picture so that a wild value can't
        // overflow the canvas's fixed point.
        map[at++] = ((values[sxSlot] + xmax) / pixel).clamp(-1e7, 1e7);
        map[at++] = ((ymax - values[sySlot]) / pixel).clamp(-1e7, 1e7);
      }
    }
    return map;
  }

  void _draw(
    PresetShape shape,
    Float64List keptValues,
    double xmax,
    double ymax,
    double pixel,
  ) {
    final memory = preset.memory;
    final values = memory.values;
    final nSlot = PresetSlots.of("n"), countSlot = PresetSlots.of("count");
    final iSlot = PresetSlots.of("i");
    final xSlot = PresetSlots.of("x"), ySlot = PresetSlots.of("y");
    final colorSlot = PresetSlots.of("color");
    final alphaSlot = PresetSlots.of("alpha");
    final sizeSlot = PresetSlots.of("size");
    final moveSlot = PresetSlots.of("move");
    final visibleSlot = PresetSlots.of("visible");

    final count = shape.points;
    var joined = false;
    var previousX = 0.0, previousY = 0.0;
    for (var n = 0; n < count; n++) {
      values[nSlot] = n.toDouble();
      values[countSlot] = count.toDouble();
      values[iSlot] = count == 1 ? 0 : n / (count - 1);
      final kept = shape.kept;
      for (var k = 0; k < kept.length; k++) {
        values[kept[k]] = keptValues[n * kept.length + k];
      }
      shape.block.run(memory);
      for (var k = 0; k < kept.length; k++) {
        keptValues[n * kept.length + k] = values[kept[k]];
      }
      if (values[visibleSlot] == 0) {
        joined = false;
        continue;
      }
      final x = ((values[xSlot] + xmax) / pixel).clamp(-1e7, 1e7);
      final y = ((ymax - values[ySlot]) / pixel).clamp(-1e7, 1e7);
      final thickness = max(1.0, values[sizeSlot].clamp(0.0, 0.2) / pixel);
      final color = PresetCanvas.pixelOf(values[colorSlot].toInt());
      final alpha = (values[alphaSlot].clamp(0.0, 1.0) * 256).round();
      if (shape.dots) {
        canvas.dot(
          x,
          y,
          diameter: thickness,
          color: color,
          alpha: alpha,
          add: shape.add,
        );
      } else if (joined && values[moveSlot] == 0) {
        canvas.line(
          previousX,
          previousY,
          x,
          y,
          thickness: thickness,
          color: color,
          alpha: alpha,
          add: shape.add,
        );
      }
      joined = true;
      previousX = x;
      previousY = y;
    }
  }
}

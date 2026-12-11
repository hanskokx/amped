/// The running picture: it has the worker draw each frame, one at a time,
/// and shows what comes back.
library;

import "dart:async";
import "dart:js_interop";
import "dart:math";
import "dart:typed_data";

import "package:amped_preset/amped_preset.dart";
import "package:universal_web/web.dart" as web;

import "messages.dart";
import "title.dart";

/// How long one answer may take before the worker is stopped.
const Duration _patience = Duration(seconds: 4);

/// The longest sides a smooth preview steps between.
const List<int> _sizes = [320, 480, 640, 800, 960];

class StudioPreview {
  StudioPreview(this.canvas);

  /// The canvas on the page.
  final web.HTMLCanvasElement canvas;

  /// The latest picture, at the size the engine drew it.
  final web.HTMLCanvasElement _picture = web.document.createElement("canvas") as web.HTMLCanvasElement;

  web.Worker? _worker;
  Timer? _watch;

  int _run = 0;
  bool _ready = false;
  bool _waiting = false;

  /// Whether to draw at the screen's own size, up to 1080p, rather than at a
  /// size that keeps the preview smooth.
  bool fullSize = false;

  int _size = _sizes.length - 1;
  double _spent = 0;
  int _timed = 0;

  String? _title;
  VisTitleStyle _style = const VisTitleStyle();

  /// What the letters sent last were made from.
  (String, int, int)? _maskOf;
  Mask? _mask;

  /// A picture arrived: its size, how long it took, and whether the drawing
  /// limit cut it short.
  void Function(int width, int height, double milliseconds, bool overBudget)? onPicture;

  /// The preset started.
  void Function()? onLoaded;

  /// The worker gave up, or took too long.
  void Function(String reason, {required bool slow})? onFailed;

  /// Whether another frame can be asked for.
  bool get idle => _ready && !_waiting;

  web.Worker _start() {
    final worker = web.Worker("/studio_worker.dart.js".toJS);
    worker.onmessage = ((web.MessageEvent event) => _receive(event.data as Message)).toJS;
    worker.onerror = ((web.Event event) {
      stop();
      onFailed?.call("The preview’s worker could not run.", slow: false);
    }).toJS;
    return worker;
  }

  /// Draws at the largest size again, for a preset that may be a light one.
  void forgetSpeed() {
    _size = _sizes.length - 1;
    _spent = 0;
    _timed = 0;
  }

  /// Starts [source] anew with the control values of [config] (JSON).
  void load(String source, String config) {
    // One still busy with an old frame is left to finish: its answer is
    // dropped, and the timer below catches it if it never does.
    final worker = _worker ??= _start();
    _ready = false;
    _waiting = true;
    _maskOf = null;
    _mask = null;
    _title = null;
    _expect();
    worker.postMessage(Message(t: "load", run: ++_run, source: source, config: config));
  }

  void stop() {
    _watch?.cancel();
    _worker?.terminate();
    _worker = null;
    _ready = false;
    _waiting = false;
  }

  void _expect() {
    _watch?.cancel();
    _watch = Timer(_patience, () {
      stop();
      onFailed?.call("A frame took more than ${_patience.inSeconds} seconds.", slow: true);
    });
  }

  /// Asks for a frame.
  void draw({
    required double time,
    required (Float32List, Float32List) samples,
    required String title,
    required int position,
    required int length,
    required double titleAge,
  }) {
    final worker = _worker;
    if (worker == null || !idle) return;
    final (width, height) = _pictureSize();
    _waiting = true;
    _expect();
    final mask = _mask;
    _mask = null;
    worker.postMessage(
      Message(
        t: "frame",
        run: _run,
        time: time,
        left: samples.$1.toJS,
        right: samples.$2.toJS,
        width: width,
        height: height,
        title: title,
        position: position,
        length: length,
        titleAge: titleAge,
        mask: mask,
      ),
    );
  }

  /// The size to draw at: the shape of the canvas on the page.
  (int, int) _pictureSize() {
    final density = web.window.devicePixelRatio;
    var width = canvas.clientWidth * density, height = canvas.clientHeight * density;
    if (width < 2 || height < 2) return (320, 180);
    if (!fullSize) {
      final scale = min(1.0, _sizes[_size] / max(width, height));
      width *= scale;
      height *= scale;
    }
    return limitVisSize(max(2, width.round()), max(2, height.round()));
  }

  void _receive(Message message) {
    if (message.run != _run) return;
    _watch?.cancel();
    _waiting = false;
    switch (message.t) {
      case "loaded":
        _ready = true;
        onLoaded?.call();
      case "failed":
        stop();
        onFailed?.call(message.reason, slow: false);
      case "picture":
        final width = message.width, height = message.height;
        if (_picture.width != width || _picture.height != height) {
          _picture
            ..width = width
            ..height = height;
        }
        final bytes = message.pixels.toDart.asUint8List();
        final data = web.ImageData(
          Uint8ClampedList.view(bytes.buffer, bytes.offsetInBytes, bytes.length).toJS,
          width,
          height.toJS,
        );
        (_picture.getContext("2d") as web.CanvasRenderingContext2D).putImageData(data, 0, 0);
        _title = message.title;
        final style = message.style;
        _style = VisTitleStyle(
          x: style.x,
          y: style.y,
          align: style.align,
          size: style.size,
          color: style.color,
          alpha: style.alpha,
        );
        paint();
        _makeMask(width, height);
        _keepSmooth(message.milliseconds);
        onPicture?.call(width, height, message.milliseconds, message.overBudget);
    }
  }

  /// Draws the latest picture and its title on the page's canvas.
  void paint() {
    final density = web.window.devicePixelRatio;
    final width = (canvas.clientWidth * density).round();
    final height = (canvas.clientHeight * density).round();
    if (width < 2 || height < 2 || _picture.width == 0) return;
    if (canvas.width != width || canvas.height != height) {
      canvas
        ..width = width
        ..height = height;
    }
    final context = canvas.getContext("2d") as web.CanvasRenderingContext2D;
    context.drawImage(_picture, 0, 0, width, height);
    if (_title case final title?) {
      paintTitle(context, title, _style, width: width, height: height, density: density);
    }
  }

  void clear() {
    _picture.width = 0;
    final context = canvas.getContext("2d") as web.CanvasRenderingContext2D;
    context.clearRect(0, 0, canvas.width, canvas.height);
  }

  /// Letters the size they are shown at, for the next frame to melt.
  void _makeMask(int width, int height) {
    final title = _title;
    if (title == null) return;
    // How much the picture is enlarged where it is shown.
    final zoom = min(canvas.clientWidth / width, canvas.clientHeight / height);
    final size = titleFontSize(
      _style.size,
      min(width, height).toDouble(),
      zoom > 0 ? titleMinSize / zoom : titleMinSize,
    ).round();
    final of = (title, size, width);
    if (of == _maskOf) return;
    _maskOf = of;
    _mask = titleMask(title, size, width);
  }

  /// Draws smaller when frames take long, and larger again when they don't.
  void _keepSmooth(double milliseconds) {
    if (fullSize) return;
    _spent += milliseconds;
    if (++_timed < 30) return;
    final average = _spent / _timed;
    _spent = 0;
    _timed = 0;
    if (average > 22 && _size > 0) {
      _size--;
    } else if (average < 8 && _size < _sizes.length - 1) {
      _size++;
    }
  }
}

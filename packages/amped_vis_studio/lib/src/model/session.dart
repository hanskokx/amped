import "dart:async";
import "dart:convert";
import "dart:math";
import "dart:ui" as ui;

import "package:amped_preset/amped_preset.dart";
import "package:flutter/widgets.dart";

import "../preview/renderer.dart";
import "../preview/title_painter.dart";
import "controller.dart";
import "document.dart";
import "toast.dart";

/// How long after the last key to look at the code.
const Duration _checkAfter = Duration(milliseconds: 300);

/// How long typing must rest before a new error is shown: longer on the line
/// being typed, which is likely half done.
const Duration _errorAfter = Duration(milliseconds: 900);
const Duration _errorAfterHere = Duration(milliseconds: 1800);

/// How long one answer may take before the preview is stopped.
const Duration _patience = Duration(seconds: 4);

/// The longest sides a smooth preview steps between.
const List<int> _sizes = [320, 480, 640, 800, 960];

/// Why the preview isn't showing the preset, in the screen's place.
class StudioErrorPanel {
  const StudioErrorPanel({
    required this.heading,
    required this.message,
    this.where,
    this.excerpt,
    this.help,
    this.after,
    this.canGo = false,
    this.canRetry = false,
  });

  final String heading;
  final String message;
  final String? where;
  final String? excerpt;
  final String? help;
  final String? after;

  /// Whether there is a line to go to, or a preview to start again.
  final bool canGo;
  final bool canRetry;
}

/// How the status line under the code reads.
enum StatusKind { normal, warning, failed }

/// What the editor can be asked to do.
abstract interface class EditorHandle {
  /// Puts the caret at [line] and [column] and brings them into view.
  void goTo(int line, int column);

  void focus();
}

/// One document, open: checking its code as it is typed, the preset running,
/// and the picture it draws. Each tab of the studio has one.
class StudioSession extends ChangeNotifier {
  StudioSession(this.controller, this.document)
    : renderer = controller.backend.createRenderer() {
    document.tracksSettings = controller.features.trackSettings;
    document.addListener(_documentChanged);
    _lastText = document.text;
    if (controller.reducedMotion && controller.features.reducedMotionPauses) {
      paused = true;
      once = true;
    }
    check(showNow: true);
  }

  final StudioController controller;
  final StudioDocument document;
  final PreviewRenderer renderer;

  /// Undo and redo of the code, which the editor keeps.
  final UndoHistoryController history = UndoHistoryController();

  EditorHandle? editor;

  late String _lastText;

  /// The latest preset that loaded, and its text.
  Preset? preset;
  String? running;

  /// Why the text in the editor doesn't load, once that is shown.
  PresetError? error;

  /// Why the preview stopped, other than the code's errors.
  String? stopped;

  StudioErrorPanel? panel;

  String status = "";
  StatusKind statusKind = StatusKind.normal;

  Timer? _checkTimer, _errorTimer, _loadTimer, _watch;

  // The preview.

  /// The preview's own time, in seconds, and when the title's song began.
  double time = 0;
  double songStart = 0;
  bool paused = false;

  /// Whether to draw one frame though paused.
  bool once = false;
  double _sinceFrame = 1;
  int _frames = 0;
  double _framesSince = 0;
  int _rate = 0;

  /// What the preview says about itself: its size, rate and cost, or that
  /// it is paused.
  String stats = "";
  bool overBudget = false;

  /// Whether to draw at the screen's own size, up to 1080p, rather than at a
  /// size that keeps the preview smooth.
  bool fullSize = false;
  int _size = _sizes.length - 1;
  double _spent = 0;
  int _timed = 0;

  /// The latest picture and its title.
  ui.Image? picture;

  /// How many pictures have been shown, for painting only what changed.
  int frameNumber = 0;
  String? pictureTitle;
  VisTitleStyle titleStyle = const VisTitleStyle();

  /// The size of the screen the picture is shown on, in logical pixels, and
  /// the pixels of the display to each.
  Size stageSize = Size.zero;
  double pixelRatio = 1;

  bool _ready = false;
  bool _waiting = false;
  bool _disposed = false;

  /// Whether the tab is the one in front: the others rest.
  bool active = true;

  /// What the letters sent last were made from, and the letters.
  (String, int, int)? _maskOf;
  VisTitleMask? _mask;
  (String, int, int)? _maskBuilding;

  // The text.

  void _documentChanged() {
    if (document.text != _lastText) {
      _lastText = document.text;
      _errorTimer?.cancel();
      _checkTimer?.cancel();
      _checkTimer = Timer(_checkAfter, check);
    }
    notifyListeners();
  }

  /// Looks at the code. An error is shown at once with [showNow], and
  /// otherwise once typing rests.
  void check({bool showNow = false}) {
    _checkTimer?.cancel();
    _errorTimer?.cancel();
    final source = document.text;
    final Preset parsed;
    try {
      parsed = Preset.parse(source);
    } on PresetError catch (problem) {
      if (showNow) {
        _showError(problem);
        return;
      }
      final wait = problem.line == document.code.caretLine
          ? _errorAfterHere
          : _errorAfter;
      if (error == null) _status("");
      _errorTimer = Timer(wait - _checkAfter, () => _showError(problem));
      return;
    }
    _clearError();
    final before = running;
    // Comments and spacing leave the running preset be.
    final changed =
        before == null || presetSignature(before) != presetSignature(source);
    preset = parsed;
    running = source;
    // Said only when the preset nears the most a frame may do.
    if (parsed.operations > Preset.maxOperations * 0.8) {
      _status(
        "This preset is close to the limit: ${_grouped(parsed.operations)} of "
        "${_grouped(Preset.maxOperations)} operations a frame.",
        StatusKind.warning,
      );
    } else {
      _status("");
    }
    if (changed || stopped != null) load();
    notifyListeners();
  }

  static String _grouped(int number) => "$number".replaceAllMapped(
    RegExp(r"(\d)(?=(\d{3})+$)"),
    (m) => "${m[1]},",
  );

  void _status(String words, [StatusKind kind = StatusKind.normal]) {
    status = words;
    statusKind = kind;
    notifyListeners();
  }

  void _showError(PresetError problem) {
    final source = document.text;
    final before = error;
    error = problem;
    stopped = null;
    document.code.errorPlace = (problem.line, problem.column);
    _status(
      "Line ${problem.line}: this preset doesn’t load.",
      StatusKind.failed,
    );
    final lines = source.split("\n");
    final index = (problem.line - 1).clamp(0, lines.length - 1);
    var column = problem.column - 1;
    if (column <= 0) {
      column = lines[index].length - lines[index].trimLeft().length;
    }
    final width = "${min(lines.length, index + 2)}".length;
    final excerpt = StringBuffer();
    for (
      var i = max(0, index - 1);
      i <= min(lines.length - 1, index + 1);
      i++
    ) {
      excerpt.writeln("${"${i + 1}".padLeft(width)} | ${lines[i]}");
      if (i == index) {
        excerpt.writeln(
          "${" " * width} | ${" " * min(column, lines[i].length)}^",
        );
      }
    }
    // Announced once, not again for the same one, unless the code it quotes
    // has changed since.
    if (before?.toString() == problem.toString() &&
        panel?.excerpt == excerpt.toString().trimRight()) {
      return;
    }
    panel = StudioErrorPanel(
      heading: "This preset doesn’t load",
      where: "Line ${problem.line}, column ${problem.column}",
      message: problem.message,
      excerpt: excerpt.toString().trimRight(),
      help: presetErrorHelp(problem, source),
      after: preset == null
          ? null
          : "The preview comes back when the code loads again.",
      canGo: true,
    );
    notifyListeners();
  }

  void _clearError() {
    if (error == null) return;
    error = null;
    document.code.errorPlace = null;
    if (stopped == null) panel = null;
  }

  /// Puts the caret at the error.
  void goToError() {
    final problem = error;
    if (problem != null) editor?.goTo(problem.line, problem.column);
  }

  /// Done typing for now: whatever is wrong can be said.
  void editorBlurred() {
    if (_errorTimer?.isActive ?? false) check(showNow: true);
  }

  /// Lays the code out the usual way, and says how that went.
  void format() {
    final String formatted;
    try {
      formatted = formatPreset(document.text);
    } on PresetError catch (problem) {
      _showError(problem);
      controller.toast(
        ToastKind.warning,
        "Can’t format yet",
        "Only code without errors can be formatted.",
      );
      return;
    }
    if (formatted == document.text) {
      controller.toast(
        ToastKind.info,
        "Already formatted",
        "Nothing to change.",
      );
      return;
    }
    replaceAll(formatted);
    controller.toast(
      ToastKind.success,
      "Formatted",
      "Undo brings back how it was.",
    );
  }

  /// Puts [text] in the editor as one edit, which undo takes back.
  void replaceAll(String text) {
    final code = document.code;
    final offset = code.selection.isValid ? code.selection.start : 0;
    code.value = TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: min(offset, text.length)),
    );
  }

  // The preview and its settings.

  /// The values to run the preset with: those the user changed.
  Object? config() => {
    for (final MapEntry(:key, :value) in document.values.entries)
      key: key == PresetVisPlugin.titleKey ? value != 0 : value,
  };

  /// Starts the latest preset that loads, anew.
  Future<void> load() async {
    final source = running;
    if (source == null || _disposed) return;
    _loadTimer?.cancel();
    stopped = null;
    if (error == null) panel = null;
    _ready = false;
    _waiting = true;
    _maskOf = null;
    _mask = null;
    pictureTitle = null;
    _expect();
    notifyListeners();
    try {
      await renderer.load(source, jsonDecode(jsonEncode(config())));
      if (_disposed || source != running) return;
      _watch?.cancel();
      _waiting = false;
      _ready = true;
      if (paused) once = true;
    } on RenderFailure catch (failure) {
      if (_disposed || source != running) return;
      _failed(failure.message, slow: false);
    }
  }

  void _expect() {
    _watch?.cancel();
    _watch = Timer(_patience, () {
      renderer.abandon();
      _ready = false;
      _waiting = false;
      _failed(
        "A frame took more than ${_patience.inSeconds} seconds.",
        slow: true,
      );
    });
  }

  void _failed(String reason, {required bool slow}) {
    _watch?.cancel();
    _ready = false;
    _waiting = false;
    stopped = reason;
    if (error != null) return;
    panel = StudioErrorPanel(
      heading: "The preview stopped",
      message: reason,
      help: slow
          ? "Your code is safe. Make the preset do less: fewer points:, a "
                "smaller grid:, or less in each repeat."
          : "Your code is safe. Restart the preview, or change the code.",
      canRetry: true,
    );
    notifyListeners();
  }

  /// From the start: time, the picture and the title's song.
  void restart() {
    time = 0;
    songStart = 0;
    if (paused) once = true;
    load();
  }

  void setPaused(bool value) {
    paused = value;
    controller.audio.setPaused(value);
    if (value) stats = "Paused";
    notifyListeners();
  }

  void setFullSize({required bool value}) {
    fullSize = value;
    if (paused) once = true;
    notifyListeners();
  }

  /// Takes in a setting the user changed, which starts the preset anew, as
  /// in the app.
  void set(String id, int value) {
    document.values[id] = value;
    document.touch();
    // A slider being dragged settles before the restart.
    _loadTimer?.cancel();
    _loadTimer = Timer(const Duration(milliseconds: 60), () {
      load();
      if (paused) once = true;
    });
  }

  /// Whether a setting differs from the preset's own.
  bool get settingsDiffer {
    final shown = preset;
    if (shown == null) return false;
    final defaults = {
      PresetVisPlugin.titleKey: shown.showTitle ? 1 : 0,
      for (final control in shown.controls) control.id: control.initial,
    };
    return document.values.entries.any((set) => set.value != defaults[set.key]);
  }

  /// The value of [control]: what the user set, or the preset's own.
  int valueOf(PresetControl control) {
    final set = document.values[control.id];
    return set != null && control.accepts(set) ? set : control.initial;
  }

  bool get titleShown =>
      (document.values[PresetVisPlugin.titleKey] ??
          ((preset?.showTitle ?? false) ? 1 : 0)) !=
      0;

  void setTitleShown({required bool value}) {
    songStart = time;
    set(PresetVisPlugin.titleKey, value ? 1 : 0);
  }

  void setSampleTitle(String title) {
    document.sampleTitle = title;
    document.touch();
    songStart = time;
  }

  void replayTitle() {
    songStart = time;
    if (paused) setPaused(false);
  }

  void resetSettings() {
    document.values.clear();
    document.touch();
    load();
  }

  // The frames.

  bool get _idle => _ready && !_waiting;

  /// Moves the preview on by [elapsed] seconds and draws a frame when one is
  /// due.
  void tick(double elapsed) {
    if (_disposed) return;
    elapsed = min(0.25, elapsed);
    _sinceFrame += elapsed;
    if (!paused) {
      time += elapsed;
      controller.audio.advance(elapsed);
    }
    _framesSince += elapsed;
    if (_framesSince >= 1) {
      _rate = (_frames / _framesSince).round();
      _frames = 0;
      _framesSince = 0;
    }
    if (error != null || stopped != null || (paused && !once)) return;
    // No faster than the app draws.
    if (!_idle || (_sinceFrame < 0.015 && !once)) return;
    _sinceFrame = 0;
    once = false;
    unawaited(_draw());
  }

  /// The size to draw at: the shape of the screen the picture is shown on.
  (int, int) _pictureSize() {
    var width = stageSize.width * pixelRatio;
    var height = stageSize.height * pixelRatio;
    if (width < 2 || height < 2) return (320, 180);
    if (!fullSize) {
      final scale = min(1.0, _sizes[_size] / max(width, height));
      width *= scale;
      height *= scale;
    }
    return limitVisSize(max(2, width.round()), max(2, height.round()));
  }

  Future<void> _draw() async {
    final (width, height) = _pictureSize();
    _waiting = true;
    _expect();
    final audio = controller.audio;
    final samples = audio.latest();
    final mask = _mask;
    _mask = null;
    final sampleTitle = audio.liveTitle ?? document.sampleTitle;
    final RenderedFrame frame;
    try {
      frame = await renderer.frame(
        FrameRequest(
          time: time,
          left: samples.$1,
          right: samples.$2,
          width: width,
          height: height,
          title: sampleTitle,
          position: audio.positionSeconds,
          length: audio.lengthSeconds,
          titleAge: time - songStart,
          mask: mask,
        ),
      );
    } on RenderFailure catch (failure) {
      if (!_disposed) _failed(failure.message, slow: false);
      return;
    }
    if (_disposed) return;
    final image = await _decode(frame);
    if (_disposed) {
      image.dispose();
      return;
    }
    _watch?.cancel();
    _waiting = false;
    final old = picture;
    picture = image;
    frameNumber++;
    if (old != null) scheduleMicrotask(old.dispose);
    pictureTitle = frame.title;
    titleStyle = frame.style;
    _frames++;
    overBudget = frame.overBudget;
    if (!paused) {
      final ms = frame.milliseconds;
      stats =
          "${frame.width} × ${frame.height} · "
          "${_rate > 0 ? "$_rate fps · " : ""}"
          "${ms.toStringAsFixed(ms < 10 ? 1 : 0)} ms a frame";
    }
    _makeMask(frame.width, frame.height);
    _keepSmooth(frame.milliseconds);
    notifyListeners();
  }

  static Future<ui.Image> _decode(RenderedFrame frame) {
    final done = Completer<ui.Image>();
    ui.decodeImageFromPixels(
      frame.pixels,
      frame.width,
      frame.height,
      ui.PixelFormat.rgba8888,
      done.complete,
    );
    return done.future;
  }

  /// Letters the size they are shown at, for the next frame to melt.
  void _makeMask(int width, int height) {
    final title = pictureTitle;
    if (title == null) return;
    // How much the picture is enlarged where it is shown.
    final zoom = stageSize.isEmpty
        ? 1.0
        : min(stageSize.width / width, stageSize.height / height);
    final size = visTitleFontSize(
      titleStyle,
      shortestSide: min(width, height).toDouble(),
      least: zoom > 0 ? visTitleMinSize / zoom : visTitleMinSize,
    ).round();
    final of = (title, size, width);
    if (of == _maskOf || of == _maskBuilding) return;
    _maskBuilding = of;
    unawaited(
      visTitleMask(title, size: size, pictureWidth: width).then((mask) {
        if (_disposed || _maskBuilding != of) return;
        _maskBuilding = null;
        _maskOf = of;
        _mask = mask;
      }),
    );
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

  /// Draws at the largest size again, for a preset that may be a light one.
  void forgetSpeed() {
    _size = _sizes.length - 1;
    _spent = 0;
    _timed = 0;
  }

  /// Takes the tab to the front, or to the back, where it rests.
  void setActive({required bool value}) {
    if (active == value) return;
    active = value;
    if (!value) {
      // What was running in the background stops: its picture stays.
      _watch?.cancel();
    } else if (_waiting) {
      _expect();
    }
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _checkTimer?.cancel();
    _errorTimer?.cancel();
    _loadTimer?.cancel();
    _watch?.cancel();
    document.removeListener(_documentChanged);
    renderer.dispose();
    picture?.dispose();
    history.dispose();
    super.dispose();
  }
}

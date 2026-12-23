import "dart:async";

import "package:amped_maki/amped_maki_core.dart";
import "package:amped_wasabi/amped_wasabi.dart";
import "package:flutter/foundation.dart";

/// The studio's debugger: it attaches to the scripts of the skin that is on
/// for preview and holds the breakpoints and watches, which stay from one
/// preview to the next.
///
/// Only one handler is stopped at a time, the first to reach a breakpoint;
/// the others run through (see `MakiDebugger`).
class SkinDebugSession extends ChangeNotifier implements WasabiScriptObserver {
  /// The line tables of the compiled scripts, by the path of the `.maki`.
  final Map<String, MakiDebugInfo> _infos = {};
  final Set<MakiBreakpoint> _breakpoints = {};
  final List<String> _watches = [];
  final Map<WasabiScriptRuntime, MakiDebugController> _controllers =
      Map.identity();
  final List<StreamSubscription<MakiDebugEvent>> _subscriptions = [];
  MakiDebugController? _paused;
  String? _root;
  int _frame = 0;
  bool _disposed = false;

  /// Told what the watched scripts say.
  void Function(String message)? onOutput;

  /// Called when a handler stops.
  VoidCallback? onPaused;

  Set<MakiBreakpoint> get breakpoints => Set.unmodifiable(_breakpoints);
  List<String> get watches => List.unmodifiable(_watches);

  /// The folder of the skin to debug: scripts of other skins are left alone.
  void debugIn(String folder) => _root = folder.replaceAll(r"\", "/");

  /// Takes the line table of a compiled script.
  void setInfo(String maki, MakiDebugInfo info) =>
      _infos[maki.toLowerCase()] = info;

  /// Watches the skins put on from now on.
  void attach() => WasabiScriptRuntime.observer = this;

  /// Lets go of every script; a stopped one is left where it is.
  void detach() {
    if (identical(WasabiScriptRuntime.observer, this)) {
      WasabiScriptRuntime.observer = null;
    }
    for (final s in _subscriptions) {
      unawaited(s.cancel());
    }
    _subscriptions.clear();
    for (final c in _controllers.values) {
      unawaited(c.dispose());
    }
    _controllers.clear();
    _paused = null;
    _root = null;
    _changed();
  }

  // --- Observer -------------------------------------------------------------

  bool _ours(WasabiScriptRuntime runtime) {
    final root = _root;
    return root != null &&
        runtime.skin.directory.path.replaceAll(r"\", "/").startsWith(root);
  }

  @override
  void runtimeStarted(WasabiScriptRuntime runtime) {
    if (!_ours(runtime)) return;
    final controller = MakiDebugController(runtime.vm);
    for (final b in _breakpoints) {
      controller.addBreakpoint(b.file, b.line);
    }
    for (final w in _watches) {
      controller.addWatch(w);
    }
    _subscriptions.add(
      controller.events.listen((event) {
        if (event is MakiDebugPausedEvent) {
          _paused = controller;
          _frame = 0;
          _changed();
          scheduleMicrotask(() {
            if (!_disposed) onPaused?.call();
          });
        } else if (event is! MakiBreakpointsEvent) {
          if (identical(_paused, controller)) _paused = null;
          _changed();
        }
      }),
    );
    _controllers[runtime] = controller;
    _changed();
  }

  @override
  void scriptLoaded(
    WasabiScriptRuntime runtime,
    MakiScript script,
    String path,
  ) {
    if (!_controllers.containsKey(runtime)) return;
    final file = path.replaceAll(r"\", "/");
    final root = runtime.skin.directory.path.replaceAll(r"\", "/");
    if (!file.startsWith(root)) return;
    final inside = file.substring(root.length).replaceFirst(RegExp("^/+"), "");
    script.debugInfo = _infos[inside.toLowerCase()];
  }

  @override
  void scriptLogged(WasabiScriptRuntime runtime, String message) {
    if (!_controllers.containsKey(runtime)) return;
    // Scripts can speak while widgets are being built.
    scheduleMicrotask(() {
      if (!_disposed) onOutput?.call(message);
    });
  }

  @override
  void runtimeDisposed(WasabiScriptRuntime runtime) {
    final controller = _controllers.remove(runtime);
    if (controller == null) return;
    if (identical(_paused, controller)) _paused = null;
    unawaited(controller.dispose());
    _changed();
  }

  // Scripts can stop or load while widgets are being built, when nothing may
  // be told to rebuild.
  void _changed() => scheduleMicrotask(() {
    if (!_disposed) notifyListeners();
  });

  // --- Breakpoints and watches ----------------------------------------------

  bool hasBreakpoint(String file, int line) =>
      _breakpoints.contains(MakiBreakpoint(file, line));

  void toggleBreakpoint(String file, int line) {
    final breakpoint = MakiBreakpoint(file, line);
    final added = !_breakpoints.remove(breakpoint);
    if (added) _breakpoints.add(breakpoint);
    for (final c in _controllers.values) {
      added ? c.addBreakpoint(file, line) : c.removeBreakpoint(file, line);
    }
    notifyListeners();
  }

  void addWatch(String name) {
    final trimmed = name.trim();
    if (trimmed.isEmpty || _watches.contains(trimmed)) return;
    _watches.add(trimmed);
    for (final c in _controllers.values) {
      c.addWatch(trimmed);
    }
    notifyListeners();
  }

  void removeWatch(String name) {
    _watches.remove(name);
    for (final c in _controllers.values) {
      c.removeWatch(name);
    }
    notifyListeners();
  }

  // --- A stopped handler ----------------------------------------------------

  /// Whether the skin being previewed has scripts to stop.
  bool get attached => _controllers.isNotEmpty;

  bool get isPaused => _paused?.isPaused ?? false;

  /// Where the stopped handler is.
  MakiDebugPaused? get stop => switch (_paused?.state) {
    final MakiDebugPaused state => state,
    _ => null,
  };

  List<MakiStackFrame> get callStack => _paused?.callStack() ?? const [];
  List<MakiVariableView> get locals =>
      _paused?.locals(frame: _frame) ?? const [];
  List<MakiVariableView> get globals => _paused?.globals() ?? const [];

  /// The watched names with their values in the chosen frame.
  Map<String, String?> get watchValues => {
    for (final name in _watches)
      name: _paused?.debugger.watch(name, frame: _frame),
  };

  /// The frame of the call stack whose variables are shown.
  int get frame => _frame;
  set frame(int value) {
    _frame = value;
    notifyListeners();
  }

  /// Stops at the next statement that runs.
  void pause() {
    for (final c in _controllers.values) {
      c.pause();
    }
  }

  void resume() => _paused?.resume();
  void stepOver() => _paused?.stepOver();
  void stepInto() => _paused?.stepInto();
  void stepOut() => _paused?.stepOut();

  @override
  void dispose() {
    detach();
    _disposed = true;
    super.dispose();
  }
}

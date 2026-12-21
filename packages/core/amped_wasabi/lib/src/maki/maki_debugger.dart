import "package:amped_maki/amped_maki_core.dart";

import "maki_binary.dart";
import "maki_vm.dart";

/// A place in a script's source, from its line table.
class MakiSourcePosition {
  const MakiSourcePosition(this.file, this.line, this.column);

  /// The source file, as the compiler named it.
  final String file;

  /// The line and column, both from 1.
  final int line;
  final int column;

  @override
  bool operator ==(Object other) =>
      other is MakiSourcePosition &&
      other.file == file &&
      other.line == line &&
      other.column == column;

  @override
  int get hashCode => Object.hash(file, line, column);

  @override
  String toString() => "$file:$line:$column";
}

/// A breakpoint: a line of a source file. When the line holds no code it
/// stops at the next line that does.
class MakiBreakpoint {
  const MakiBreakpoint(this.file, this.line);

  final String file;
  final int line;

  @override
  bool operator ==(Object other) =>
      other is MakiBreakpoint && other.file == file && other.line == line;

  @override
  int get hashCode => Object.hash(file, line);

  @override
  String toString() => "$file:$line";
}

/// One entry of the call stack of a stopped handler.
class MakiStackFrame {
  const MakiStackFrame({
    required this.index,
    required this.ip,
    required this.function,
    required this.position,
  });

  /// 0 for the code that is stopped, then each caller, ending with the
  /// handler itself.
  final int index;

  /// The code offset in the script's binary.
  final int ip;

  /// The function or handler (`add`, `System.onScriptLoaded`), or null
  /// without a line table.
  final String? function;

  /// The source line, or null without a line table.
  final MakiSourcePosition? position;

  @override
  String toString() => "${function ?? "?"} at ${position ?? "0x$ip"}";
}

/// A variable of a stopped script with its value as text.
class MakiVariableView {
  const MakiVariableView({
    required this.name,
    required this.type,
    required this.value,
    required this.isParameter,
    required this.function,
  });

  final String name;

  /// The MAKI type as the language writes it: `Int`, `String`, `Group`, ...
  final String type;

  /// The value rendered as text; strings are quoted.
  final String value;

  /// Whether it is an argument of [function].
  final bool isParameter;

  /// The function that declares it, or null for a global.
  final String? function;

  @override
  String toString() => "$name = $value";
}

/// Why a handler stopped.
enum MakiPauseReason { breakpoint, step, request }

/// How a resumed handler goes on.
enum _Mode { run, into, over, out }

/// A stepping debugger for a [MakiVm]: breakpoints by file and line,
/// pausing, stepping, and a look at the stack and variables of what is
/// stopped.
///
/// The VM is synchronous, so a stop does not block anything: the handler that
/// hit it is suspended, its [MakiVm.run] returns, and the host goes on. A
/// command ([resume], [stepOver], ...) continues the suspended handler and
/// returns when it stops again or ends. Only the outermost handler of an
/// event can stop; one that a script's native call runs inside another
/// cannot (the host's calls sit above it), so it runs through. A handler's
/// answer is lost once it has been stopped.
///
/// Attaching one costs nothing until it has something to stop at: the VM
/// asks only when a debugger is set, and without one its loop does no extra
/// work.
class MakiDebugger implements MakiDebugHook {
  MakiDebugger(this.vm) {
    vm.debugHook = this;
  }

  final MakiVm vm;

  final Set<MakiBreakpoint> _breakpoints = {};
  int _version = 0;
  final Expando<_Resolved> _resolved = Expando();
  final Expando<Map<int, MakiLineEntry>> _starts = Expando(); // by line table

  _Mode _mode = _Mode.run;
  int _startDepth = 0;
  bool _pauseNext = false;
  MakiPauseReason _reason = MakiPauseReason.request;

  /// Told when a handler stops, and when a stopped one ends.
  void Function(MakiSuspendedRun run, MakiPauseReason reason)? onPaused;
  void Function(MakiSuspendedRun run)? onFinished;

  /// Lets go of the VM.
  void detach() {
    if (identical(vm.debugHook, this)) vm.debugHook = null;
  }

  // --- Breakpoints ----------------------------------------------------------

  /// The breakpoints set.
  Set<MakiBreakpoint> get breakpoints => Set.unmodifiable(_breakpoints);

  /// Adds a breakpoint; false when there already was one.
  bool addBreakpoint(MakiBreakpoint breakpoint) {
    final added = _breakpoints.add(breakpoint);
    if (added) _version++;
    return added;
  }

  bool removeBreakpoint(MakiBreakpoint breakpoint) {
    final removed = _breakpoints.remove(breakpoint);
    if (removed) _version++;
    return removed;
  }

  void clearBreakpoints() {
    if (_breakpoints.isEmpty) return;
    _breakpoints.clear();
    _version++;
  }

  /// Where [breakpoint] stops in [script]: the code offsets of its line (or
  /// of the next line with code); empty when the script has no line table
  /// or no such file.
  List<int> offsetsOf(MakiScript script, MakiBreakpoint breakpoint) =>
      script.debugInfo?.offsetsForLine(breakpoint.file, breakpoint.line) ??
      const [];

  // --- Commands -------------------------------------------------------------

  /// Whether a handler is stopped.
  bool get isPaused => vm.suspended != null;

  /// Stops at the next statement that runs; with a handler already stopped
  /// it does nothing.
  void pause() {
    if (isPaused) return;
    _pauseNext = true;
    _reason = MakiPauseReason.request;
  }

  /// Continues until a breakpoint or the end of the handler.
  void resume() => _go(_Mode.run);

  /// Runs the current statement, calls included, and stops at the next one in
  /// the same function (or in the caller, when this one returns).
  void stepOver() => _go(_Mode.over);

  /// Stops at the next statement, going into a call.
  void stepInto() => _go(_Mode.into);

  /// Runs until the current function returns, and stops in its caller.
  void stepOut() => _go(_Mode.out);

  void _go(_Mode mode) {
    final run = vm.suspended;
    if (run == null) return;
    _mode = mode;
    _startDepth = run.depth;
    _pauseNext = false;
    vm.continueSuspended();
  }

  // --- MakiDebugHook --------------------------------------------------------

  @override
  bool shouldPause(MakiScript script, int ip, int depth) {
    // Another handler running while one is stopped goes through.
    if (vm.suspended != null) return false;
    if (_pauseNext) {
      final info = script.debugInfo;
      // With a line table a stop is on a statement; without one, anywhere.
      if (info == null || _startOf(script, ip) != null) {
        _reason = MakiPauseReason.request;
        return true;
      }
      return false;
    }
    if (_mode == _Mode.run && _breakpoints.isEmpty) return false;
    final info = script.debugInfo;
    if (info == null) return false;
    final start = _startOf(script, ip);
    if (start == null) return false;
    if (_breakpoints.isNotEmpty && _offsetsFor(script, info).contains(ip)) {
      _reason = MakiPauseReason.breakpoint;
      return true;
    }
    final stop = switch (_mode) {
      _Mode.run => false,
      _Mode.into => true,
      _Mode.over => depth <= _startDepth,
      _Mode.out => depth < _startDepth,
    };
    if (stop) _reason = MakiPauseReason.step;
    return stop;
  }

  @override
  void paused(MakiSuspendedRun run) {
    _pauseNext = false;
    _mode = _Mode.run;
    onPaused?.call(run, _reason);
  }

  @override
  void finished(MakiSuspendedRun run) {
    _mode = _Mode.run;
    _pauseNext = false;
    onFinished?.call(run);
  }

  MakiLineEntry? _startOf(MakiScript script, int ip) {
    final info = script.debugInfo;
    if (info == null) return null;
    final map = _starts[info] ??= {
      for (final entry in info.lines) entry.offset: entry,
    };
    return map[ip];
  }

  Set<int> _offsetsFor(MakiScript script, MakiDebugInfo info) {
    var cached = _resolved[script];
    if (cached == null ||
        cached.version != _version ||
        !identical(cached.info, info)) {
      cached = _Resolved(_version, info, {
        for (final b in _breakpoints) ...info.offsetsForLine(b.file, b.line),
      });
      _resolved[script] = cached;
    }
    return cached.offsets;
  }

  // --- Looking at a stopped handler -------------------------------------------

  /// The script of the stopped handler, or null.
  MakiScript? get pausedScript => vm.suspended?.script;

  /// Where the stopped handler is, or null when nothing is stopped or the
  /// script has no line table.
  MakiSourcePosition? get position {
    final run = vm.suspended;
    return run == null ? null : _positionAt(run.script, run.ip);
  }

  /// The call stack of the stopped handler, the innermost first; empty when
  /// nothing is stopped.
  List<MakiStackFrame> callStack() {
    final run = vm.suspended;
    if (run == null) return const [];
    final script = run.script;
    final returns = run.returnAddresses;
    final info = script.debugInfo;
    // A return address points after the call; one byte back is inside it.
    final ips = [run.ip, for (final r in returns.reversed) r - 1];
    return [
      for (final (i, ip) in ips.indexed)
        MakiStackFrame(
          index: i,
          ip: ip,
          function: info?.functionAt(ip)?.name,
          position: _positionAt(script, ip),
        ),
    ];
  }

  /// The globals of the stopped script, with values.
  List<MakiVariableView> globals() {
    final run = vm.suspended;
    final info = run?.script.debugInfo;
    if (run == null || info == null) return const [];
    return [
      for (final entry in info.variables)
        if (entry.isGlobal) _view(run.script, entry),
    ];
  }

  /// The arguments and locals of the function in [frame] (0 is the stopped
  /// code), arguments first. Locals are static in MAKI, so a function that
  /// is open twice shows one set of values.
  List<MakiVariableView> locals({int frame = 0}) {
    final run = vm.suspended;
    final info = run?.script.debugInfo;
    if (run == null || info == null) return const [];
    final frames = callStack();
    if (frame < 0 || frame >= frames.length) return const [];
    final function = frames[frame].function;
    if (function == null) return const [];
    final mine =
        [
          for (final entry in info.variables)
            if (entry.function == function) entry,
        ]..sort(
          (a, b) => a.isParameter == b.isParameter
              ? a.index.compareTo(b.index)
              : (a.isParameter ? -1 : 1),
        );
    return [for (final entry in mine) _view(run.script, entry)];
  }

  /// The value of the variable [name] (any case) as text: a local or argument
  /// of the function in [frame] first, then a global; null when there is none
  /// (or nothing is stopped). Only names are looked up, never expressions.
  String? watch(String name, {int frame = 0}) {
    final wanted = name.trim().toLowerCase();
    for (final view in [...locals(frame: frame), ...globals()]) {
      if (view.name.toLowerCase() == wanted) return view.value;
    }
    return null;
  }

  MakiSourcePosition? _positionAt(MakiScript script, int ip) {
    final info = script.debugInfo;
    final entry = info?.lineAt(ip);
    if (info == null || entry == null) return null;
    return MakiSourcePosition(info.files[entry.file], entry.line, entry.column);
  }

  MakiVariableView _view(MakiScript script, MakiVariableEntry entry) {
    final variable = script.variables[entry.index];
    return MakiVariableView(
      name: entry.name,
      type: _typeName(variable),
      value: renderMakiValue(variable.value),
      isParameter: entry.isParameter,
      function: entry.function,
    );
  }

  static String _typeName(MakiVariable variable) {
    return switch (variable.type) {
      MakiType.int_ => "Int",
      MakiType.float => "Float",
      MakiType.double_ => "Double",
      MakiType.boolean => "Boolean",
      MakiType.string => "String",
      MakiType.any => "Any",
      _ =>
        makiClasses[variable.info.className]?.name ??
            variable.info.className ??
            "Object",
    };
  }
}

class _Resolved {
  _Resolved(this.version, this.info, this.offsets);
  final int version;
  final MakiDebugInfo info;
  final Set<int> offsets;
}

/// A script value as text: strings in quotes, objects by class name.
String renderMakiValue(Object? value) {
  switch (value) {
    case null:
      return "null";
    case final String text:
      final escaped = text
          .replaceAll(r"\", r"\\")
          .replaceAll('"', r'\"')
          .replaceAll("\n", r"\n");
      return escaped.length > 200
          ? '"${escaped.substring(0, 200)}..."'
          : '"$escaped"';
    case final bool flag:
      return flag ? "true" : "false";
    case final MakiObject object:
      return makiClasses[object.makiClass]?.name ?? object.makiClass;
    default:
      return "$value";
  }
}

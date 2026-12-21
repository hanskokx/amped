import "dart:async";

import "maki_debugger.dart";
import "maki_vm.dart";

/// Where a debugged script is, as a UI shows it.
sealed class MakiDebugState {
  const MakiDebugState();
}

/// Nothing is stopped: scripts run as usual.
final class MakiDebugRunning extends MakiDebugState {
  const MakiDebugRunning();
}

/// A handler is stopped before a statement.
final class MakiDebugPaused extends MakiDebugState {
  const MakiDebugPaused({
    required this.reason,
    required this.position,
    required this.script,
    required this.function,
  });

  final MakiPauseReason reason;

  /// Where, or null when the script has no line table.
  final MakiSourcePosition? position;

  /// The script's name.
  final String script;

  /// The function or handler, or null without a line table.
  final String? function;
}

/// The handler that was stopped has run to its end.
final class MakiDebugFinished extends MakiDebugState {
  const MakiDebugFinished();
}

/// Something a UI reacts to.
sealed class MakiDebugEvent {
  const MakiDebugEvent();
}

/// A handler stopped; [state] says where.
final class MakiDebugPausedEvent extends MakiDebugEvent {
  const MakiDebugPausedEvent(this.state);
  final MakiDebugPaused state;
}

/// A command continued the stopped handler.
final class MakiDebugResumedEvent extends MakiDebugEvent {
  const MakiDebugResumedEvent();
}

/// The stopped handler ended.
final class MakiDebugFinishedEvent extends MakiDebugEvent {
  const MakiDebugFinishedEvent();
}

/// The set of breakpoints changed.
final class MakiBreakpointsEvent extends MakiDebugEvent {
  const MakiBreakpointsEvent(this.breakpoints);
  final Set<MakiBreakpoint> breakpoints;
}

/// What a debugger UI drives: the state of the debugged VM, a stream of what
/// happens, the commands, and the views of the stopped handler. Pure Dart;
/// the UI listens to [events] and reads [state], then asks for [callStack],
/// [locals] and [globals] when it is [MakiDebugPaused].
///
/// Everything is synchronous (see [MakiDebugger]): a command returns when the
/// handler stops again or ends, with the events already sent. [events] is a
/// broadcast stream that delivers while the command runs, so a listener
/// should not call another command from inside its callback.
class MakiDebugController {
  MakiDebugController(MakiVm vm) : debugger = MakiDebugger(vm) {
    debugger
      ..onPaused = _paused
      ..onFinished = _finished;
  }

  /// The engine, for what the controller does not wrap.
  final MakiDebugger debugger;

  final StreamController<MakiDebugEvent> _events =
      StreamController<MakiDebugEvent>.broadcast(sync: true);

  MakiDebugState _state = const MakiDebugRunning();
  final List<String> _watches = [];

  /// What happens, in order.
  Stream<MakiDebugEvent> get events => _events.stream;

  MakiDebugState get state => _state;

  bool get isPaused => _state is MakiDebugPaused;

  void _set(MakiDebugEvent event, MakiDebugState state) {
    _state = state;
    _events.add(event);
  }

  void _paused(MakiSuspendedRun run, MakiPauseReason reason) {
    final frames = debugger.callStack();
    final state = MakiDebugPaused(
      reason: reason,
      position: debugger.position,
      script: run.script.name,
      function: frames.isEmpty ? null : frames.first.function,
    );
    _set(MakiDebugPausedEvent(state), state);
  }

  void _finished(MakiSuspendedRun run) =>
      _set(const MakiDebugFinishedEvent(), const MakiDebugFinished());

  // --- Breakpoints and watches -----------------------------------------------

  Set<MakiBreakpoint> get breakpoints => debugger.breakpoints;

  void addBreakpoint(String file, int line) {
    if (debugger.addBreakpoint(MakiBreakpoint(file, line))) {
      _events.add(MakiBreakpointsEvent(debugger.breakpoints));
    }
  }

  void removeBreakpoint(String file, int line) {
    if (debugger.removeBreakpoint(MakiBreakpoint(file, line))) {
      _events.add(MakiBreakpointsEvent(debugger.breakpoints));
    }
  }

  /// Adds the breakpoint, or removes it when it is set.
  void toggleBreakpoint(String file, int line) {
    final breakpoint = MakiBreakpoint(file, line);
    if (debugger.breakpoints.contains(breakpoint)) {
      removeBreakpoint(file, line);
    } else {
      addBreakpoint(file, line);
    }
  }

  void clearBreakpoints() {
    if (debugger.breakpoints.isEmpty) return;
    debugger.clearBreakpoints();
    _events.add(MakiBreakpointsEvent(debugger.breakpoints));
  }

  /// The variable names being watched.
  List<String> get watches => List.unmodifiable(_watches);

  void addWatch(String name) {
    final trimmed = name.trim();
    if (trimmed.isNotEmpty && !_watches.contains(trimmed)) {
      _watches.add(trimmed);
    }
  }

  void removeWatch(String name) => _watches.remove(name);

  /// Each watched name with its value now, or null where the name is not a
  /// variable of the stopped function or script (or nothing is stopped).
  Map<String, String?> watchValues({int frame = 0}) => {
    for (final name in _watches) name: debugger.watch(name, frame: frame),
  };

  // --- Commands ---------------------------------------------------------------

  /// Stops at the next statement that runs.
  void pause() => debugger.pause();

  void resume() => _command(debugger.resume);

  void stepOver() => _command(debugger.stepOver);

  void stepInto() => _command(debugger.stepInto);

  void stepOut() => _command(debugger.stepOut);

  void _command(void Function() go) {
    if (!isPaused) return;
    // Back to running first, so the stop or end the command reaches is what
    // the UI sees last.
    _set(const MakiDebugResumedEvent(), const MakiDebugRunning());
    go();
  }

  // --- Looking -------------------------------------------------------------------

  List<MakiStackFrame> callStack() => debugger.callStack();

  List<MakiVariableView> locals({int frame = 0}) =>
      debugger.locals(frame: frame);

  List<MakiVariableView> globals() => debugger.globals();

  /// Lets go of the VM and closes [events].
  Future<void> dispose() async {
    debugger.detach();
    await _events.close();
  }
}

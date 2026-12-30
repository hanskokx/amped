import "dart:isolate";
import "dart:ui";

import "log_file.dart";

/// Sees to it that one isolate of the process at a time has the [LogFile] of a
/// writer open. The lock on the file does not: it holds back other processes
/// only. A phone can run several engines in one process, each with an isolate
/// of its own.
///
/// Whoever claims a writer has it until its isolate ends.
abstract final class LogClaim {
  /// How long the isolate that has a writer gets to say that it still runs. It
  /// answers between two events and even inside one, so this is ample.
  static const Duration _patience = Duration(seconds: 1);

  /// Claims [writer] for this isolate, and returns whether it has it now: not
  /// when another one has it that still runs. It is only slow, by
  /// [_patience], when the isolate that had it is gone.
  static Future<bool> take(String writer) async {
    final String name = "Amped log of $writer";
    final SendPort own = Isolate.current.controlPort;
    if (IsolateNameServer.registerPortWithName(own, name)) return true;
    final SendPort? holder = IsolateNameServer.lookupPortByName(name);
    if (holder == own) return true;
    if (holder != null && await _runs(holder)) return false;
    return _replace(holder, own, name);
  }

  /// Whether the isolate that [control] controls still runs.
  static Future<bool> _runs(SendPort control) async {
    final ReceivePort answer = ReceivePort();
    Isolate(control).ping(answer.sendPort, priority: Isolate.immediate);
    final bool answered = await answer
        .map((_) => true)
        .first
        .timeout(_patience, onTimeout: () => false);
    answer.close();
    return answered;
  }

  /// Puts [own] in the place of [gone] under [name], unless another isolate was
  /// first. Only one isolate at a time gets past the first line.
  static bool _replace(SendPort? gone, SendPort own, String name) {
    final String turn = "$name, turn";
    if (!IsolateNameServer.registerPortWithName(own, turn)) return false;
    try {
      if (IsolateNameServer.lookupPortByName(name) == gone) {
        IsolateNameServer.removePortNameMapping(name);
      }
      return IsolateNameServer.registerPortWithName(own, name);
    } finally {
      IsolateNameServer.removePortNameMapping(turn);
    }
  }
}

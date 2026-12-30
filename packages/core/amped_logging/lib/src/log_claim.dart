import "dart:isolate";
import "dart:ui";

import "log_file.dart";

/// Sees to it that the [LogFile] of a writer that was opened last is the only
/// one in use, over all engines of the process. The lock on the file does not:
/// except on Windows, it holds back other processes only.
///
/// The newest claim wins at once. An engine that ends can't say so, and asking
/// it would hold up a start; the one that lost finds out before it writes.
/// Phones run the main isolates of all engines on one thread, so nothing comes
/// between the opening and the claim, or between a look at it and the write.
class LogClaim {
  /// Takes [writer] from whoever has it.
  LogClaim.take(String writer) : _name = "Amped log of $writer" {
    while (!IsolateNameServer.registerPortWithName(_token, _name)) {
      IsolateNameServer.removePortNameMapping(_name);
    }
  }

  final String _name;

  /// Stands for this claim. Nothing is ever sent to it: a port is only what
  /// engines can share under a name, and no two are the same.
  final SendPort _token = _unusedPort();

  static SendPort _unusedPort() {
    final RawReceivePort port = RawReceivePort()..close();
    return port.sendPort;
  }

  /// Whether nobody has taken the writer since.
  bool get isCurrent => IsolateNameServer.lookupPortByName(_name) == _token;
}

import "dart:async";
import "dart:io";

import "package:amped_logging/src/log_entry.dart";
import "package:amped_logging/src/log_file.dart";

/// Writes two lines to the log in the folder it is given, then waits to be
/// killed.
Future<void> main(List<String> arguments) async {
  final LogFile file = LogFile.open(Directory(arguments.first), writer: "app");
  for (final String message in ["one", "two"]) {
    file.add(
      LogEntry(time: DateTime.now(), level: "info", message: message),
    );
  }
  stdout.writeln("written");
  await stdout.flush();
  await Completer<void>().future.timeout(
    const Duration(minutes: 1),
    onTimeout: file.close,
  );
}

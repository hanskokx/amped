import "dart:io";
import "dart:isolate";

import "package:amped_logging/amped_logging.dart";
import "package:flutter_test/flutter_test.dart";

/// What the isolate of another engine does: it logs to a file until it is
/// killed.
Future<void> _logElsewhere((Directory, SendPort) message) async {
  final (Directory folder, SendPort ready) = message;
  await Arcane.logger.registerInterface(AppLogging.recent);
  Arcane.log("from the other engine");
  await AppLogging.openFile(folder, writer: "app");
  // It has to stay alive, which an open port sees to.
  ready.send(ReceivePort().sendPort);
}

// In a file of its own: an isolate keeps its claim on the log until it ends, so
// the other one has to come first.
void main() {
  test("another engine of the process keeps the file while it runs", () async {
    final Directory folder = Directory.systemTemp.createTempSync("amped_log");
    addTearDown(() {
      Arcane.logger.reset();
      folder.deleteSync(recursive: true);
    });
    await Arcane.logger.registerInterface(AppLogging.recent);
    final ReceivePort ready = ReceivePort();
    final ReceivePort gone = ReceivePort();
    final Isolate other = await Isolate.spawn(_logElsewhere, (
      folder,
      ready.sendPort,
    ), onExit: gone.sendPort);
    await ready.first;

    await AppLogging.openFile(folder, writer: "app");
    Arcane.log("only in memory");
    expect(LogFile.previousRun(folder, writer: "app"), isNull);
    expect(
      AppLogging.report(environment: ""),
      contains("Another engine has the log file open"),
    );

    other.kill(priority: Isolate.immediate);
    await gone.first;
    await AppLogging.openFile(folder, writer: "app");
    expect(
      LogFile.previousRun(folder, writer: "app")!.entries.single.message,
      "from the other engine",
    );
  });
}

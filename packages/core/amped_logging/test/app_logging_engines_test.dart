import "dart:io";
import "dart:isolate";

import "package:amped_logging/amped_logging.dart";
import "package:flutter_test/flutter_test.dart";

/// What the isolate of another engine does: it opens the log, and logs what it
/// is sent until it is killed.
Future<void> _logElsewhere((Directory, SendPort) message) async {
  final (Directory folder, SendPort answers) = message;
  await Arcane.logger.registerInterface(AppLogging.recent);
  AppLogging.openFile(folder, writer: "app");
  final ReceivePort orders = ReceivePort();
  answers.send(orders.sendPort);
  await for (final Object? order in orders) {
    Arcane.log("$order");
    answers.send("logged");
  }
}

void main() {
  late Directory folder;
  late Isolate other;
  late Stream<Object?> answers;
  late SendPort orders;

  setUp(() async {
    folder = Directory.systemTemp.createTempSync("amped_log");
    AppLogging.recent.clear();
    await Arcane.logger.registerInterface(AppLogging.recent);
    final ReceivePort port = ReceivePort();
    answers = port.asBroadcastStream();
    other = await Isolate.spawn(_logElsewhere, (folder, port.sendPort));
    orders = (await answers.first)! as SendPort;
  });

  tearDown(() {
    other.kill(priority: Isolate.immediate);
    Arcane.logger.reset();
    folder.deleteSync(recursive: true);
  });

  Future<void> logElsewhere(String message) async {
    final Future<Object?> logged = answers.first;
    orders.send(message);
    await logged;
  }

  void open() => AppLogging.openFile(folder, writer: "app");

  List<String> previous() => [
    for (final LogEntry entry in LogFile.previousRun(
      folder,
      writer: "app",
    )!.entries)
      entry.message,
  ];

  test("an engine that has ended does not hold up the next one", () async {
    await logElsewhere("theirs");
    final ReceivePort gone = ReceivePort();
    other
      ..addOnExitListener(gone.sendPort)
      ..kill(priority: Isolate.immediate);
    await gone.first;

    // Nothing is waited for: the file is there when this returns.
    open();
    expect(previous(), ["theirs"]);
    Arcane.log("ours");
    open();
    expect(previous(), ["ours"]);
  });

  test("an engine that still runs stops writing once another opens", () async {
    await logElsewhere("theirs");
    open();
    Arcane.log("ours");
    // Enough to start a new file over and over, were it still writing.
    for (int i = 0; i < 100; i++) {
      await logElsewhere("late ${"x" * 60000}");
    }
    Arcane.log("still ours");

    expect(previous(), ["theirs"]);
    open();
    expect(previous(), ["ours", "still ours"]);
  });
}

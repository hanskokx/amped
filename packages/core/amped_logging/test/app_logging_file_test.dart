import "dart:io";

import "package:amped_logging/amped_logging.dart";
import "package:flutter/foundation.dart";
import "package:flutter_test/flutter_test.dart";

void main() {
  final originalPrint = debugPrint;
  final originalOnError = PlatformDispatcher.instance.onError;
  final originalFrameworkError = FlutterError.onError;
  late Directory folder;

  setUp(() async {
    folder = Directory.systemTemp.createTempSync("amped_log");
    await AppLogging.init();
  });

  tearDown(() {
    debugPrint = originalPrint;
    PlatformDispatcher.instance.onError = originalOnError;
    FlutterError.onError = originalFrameworkError;
    Arcane.logger.reset();
    folder.deleteSync(recursive: true);
  });

  Future<void> open() => AppLogging.openFile(folder, writer: "app");

  /// What the next run finds of this one.
  Future<LogRun> nextRun() async {
    await open();
    return LogFile.previousRun(folder, writer: "app")!;
  }

  List<String> messages(LogRun run) => [
    for (final LogEntry entry in run.entries) entry.message,
  ];

  test("the file has what was logged before it was opened, once", () async {
    Arcane.log("early");
    await open();
    Arcane.log("late");
    expect(messages(await nextRun()), ["early", "late"]);
  });

  test("the file takes masked events and framework errors", () async {
    final shown = <FlutterErrorDetails>[];
    FlutterError.onError = shown.add;
    await AppLogging.init();
    await open();
    Arcane.log("signed in token=abc123");
    FlutterError.reportError(
      FlutterErrorDetails(exception: StateError("broken layout")),
    );

    final String text = (await nextRun()).entries
        .map((entry) => entry.toJsonLine())
        .join("\n");
    expect(text, contains("signed in"));
    expect(text, isNot(contains("abc123")));
    expect(text, contains("broken layout"));
    expect(shown, hasLength(1));
  });

  test("the next run knows whether this one was marked clean", () async {
    Arcane.log("something");
    await open();
    expect((await nextRun()).endedCleanly, isFalse);
    AppLogging.markClean();
    expect((await nextRun()).endedCleanly, isTrue);
    AppLogging.markClean();
    AppLogging.markRunning();
    expect((await nextRun()).endedCleanly, isFalse);
  });

  test("opening twice at once leaves one file open", () async {
    await Future.wait([open(), open()]);
    Arcane.log("once");
    expect(messages(await nextRun()).where((m) => m == "once"), hasLength(1));
  });

  test("a folder that can't be written leaves the log in memory", () async {
    final file = File("${folder.path}/taken")..createSync();
    await AppLogging.openFile(Directory(file.path), writer: "app");
    Arcane.log("kept");
    AppLogging.markClean();

    final String report = AppLogging.report(environment: "- here");
    expect(report, contains("kept"));
    expect(report, isNot(contains("Previous run")));
  });

  test("a report has the run before and this one", () async {
    Arcane.log("before the crash");
    await open();
    await AppLogging.init();
    await open();
    Arcane.log("after it");

    final String report = AppLogging.report(environment: "- here");
    expect(report, contains("- here"));
    expect(
      report,
      matches(
        RegExp(
          "did not end cleanly.*before the crash.*This run.*after it",
          dotAll: true,
        ),
      ),
    );
  });
}

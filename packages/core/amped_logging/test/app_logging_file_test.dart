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

  void open() => AppLogging.openFile(folder, writer: "app");

  /// What the next run finds of this one.
  LogRun nextRun() {
    open();
    return LogFile.previousRun(folder, writer: "app")!;
  }

  List<String> messages(LogRun run) => [
    for (final LogEntry entry in run.entries) entry.message,
  ];

  test("the file has what was logged before it was opened, once", () async {
    Arcane.log("early");
    open();
    Arcane.log("late");
    expect(messages(nextRun()), ["early", "late"]);
  });

  test("the file takes masked events and framework errors", () async {
    final shown = <FlutterErrorDetails>[];
    FlutterError.onError = shown.add;
    await AppLogging.init();
    open();
    Arcane.log("signed in token=abc123");
    FlutterError.reportError(
      FlutterErrorDetails(exception: StateError("broken layout")),
    );

    final String text = nextRun().entries
        .map((entry) => entry.toJsonLine())
        .join("\n");
    expect(text, contains("signed in"));
    expect(text, isNot(contains("abc123")));
    expect(text, contains("broken layout"));
    expect(shown, hasLength(1));
  });

  test("the next run knows whether this one was marked clean", () async {
    Arcane.log("something");
    open();
    expect(nextRun().endedCleanly, isFalse);
    AppLogging.markClean();
    expect(nextRun().endedCleanly, isTrue);
    AppLogging.markClean();
    AppLogging.markRunning();
    expect(nextRun().endedCleanly, isFalse);
  });

  test("a bug while opening does not stop the start", () {
    // Only app and background are writers, so this throws an ArgumentError.
    AppLogging.openFile(folder, writer: "nobody");
    expect(
      AppLogging.report(environment: ""),
      contains("Could not open the log file"),
    );
  });

  test("a folder that can't be written leaves the log in memory", () async {
    final file = File("${folder.path}/taken")..createSync();
    AppLogging.openFile(Directory(file.path), writer: "app");
    Arcane.log("kept");
    AppLogging.markClean();

    final String report = AppLogging.report(environment: "- here");
    expect(report, contains("kept"));
    expect(report, isNot(contains("Previous run")));
  });

  test("a report has the run before and this one", () async {
    Arcane.log("before the crash");
    open();
    await AppLogging.init();
    open();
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

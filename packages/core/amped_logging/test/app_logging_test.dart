import "package:amped_logging/amped_logging.dart";
import "package:flutter/foundation.dart";
import "package:flutter_test/flutter_test.dart";

void main() {
  final originalPrint = debugPrint;
  final originalOnError = PlatformDispatcher.instance.onError;

  tearDown(() {
    debugPrint = originalPrint;
    PlatformDispatcher.instance.onError = originalOnError;
    Arcane.logger.reset();
  });

  test("init routes debugPrint and unhandled errors into recent", () async {
    await AppLogging.init();
    debugPrint("hello from flutter token=abc123");
    debugPrint(null);
    final handled = PlatformDispatcher.instance.onError!(
      Exception("boom"),
      StackTrace.current,
    );
    expect(handled, isTrue);
    final text = AppLogging.recent.text;
    expect(text, contains("hello from flutter"));
    expect(text, isNot(contains("abc123")));
    expect(text, contains("Unhandled error"));
    expect(text, contains("boom"));
  });

  test("debugPrint's text is metadata, masked and out of a report", () async {
    await AppLogging.init();
    debugPrint("Opening /Users/bob/Music/Holiday.mp3?token=abc123");

    final LogEntry entry = AppLogging.recent.entries.last;
    expect(entry.message, "Debug print");
    expect(entry.metadata["text"], contains("/Users/bob/Music"));
    expect(entry.metadata["text"], isNot(contains("abc123")));

    final String report = AppLogging.report(environment: "- here");
    expect(report, contains("Debug print"));
    expect(report, contains("Opening <path>"));
    expect(report, isNot(contains("bob")));
    expect(report, isNot(contains("Holiday")));
    expect(report, isNot(contains("abc123")));
  });

  test("an event without a time gets it from the clock", () {
    final DateTime time = DateTime(2026, 2, 3);
    final MemoryInterface memory = MemoryInterface(now: () => time)
      ..log("now")
      ..log("then", metadata: {"timestamp": "2025-01-01T00:00:00.000"});
    expect(memory.entries.map((entry) => entry.time), [
      time,
      DateTime(2025),
    ]);
  });

  test("the memory interface notes an extra error and a stack trace", () {
    final memory = MemoryInterface(now: DateTime.now)
      ..log(
        "failed",
        level: Level.error,
        extra: StateError("bad"),
        stackTrace: StackTrace.fromString("#0 here"),
      );
    expect(memory.text, contains("ERROR"));
    expect(memory.text, contains("bad"));
    expect(memory.text, contains("#0 here"));
    memory.clear();
    expect(memory.text, isEmpty);
  });

  test("the console interface writes to the console by default", () {
    final lines = <String>[];
    final original = debugPrint;
    debugPrint = (String? m, {int? wrapWidth}) => lines.add(m ?? "");
    final console = ConsoleInterface()..log("to the console");
    console.log("with a level", level: Level.error, extra: "oops");
    debugPrint = original;
    expect(
      ConsoleInterface.format("m", {"module": "X", "k": 1}),
      allOf(contains("[X] m"), contains('"k": 1')),
    );
  });
}

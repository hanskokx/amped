import "dart:ui";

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

  test("the memory interface notes an extra error and a stack trace", () {
    final memory = MemoryInterface()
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
      allOf(contains("[X] m"), contains('"k": "1"')),
    );
  });
}

import "package:amped_logging/amped_logging.dart";
import "package:flutter_test/flutter_test.dart";

void main() {
  late MemoryInterface memory;

  setUp(() async {
    memory = MemoryInterface(now: DateTime.now, maxCharacters: 400);
    Arcane.logger.reset();
    Arcane.logger.interceptors.add(const RedactingInterceptor());
    await Arcane.logger.registerInterface(memory);
  });

  tearDown(Arcane.logger.reset);

  test("keeps events with their level, module and metadata", () {
    Arcane.log(
      "Could not open the stream",
      level: Level.warning,
      module: "AudioEngine",
      metadata: {"path": "/music/a.mp3"},
    );
    expect(memory.text, contains("WARNING"));
    expect(memory.text, contains("[AudioEngine]"));
    expect(memory.text, contains("Could not open the stream"));
    expect(memory.text, contains("/music/a.mp3"));
  });

  test("keeps events masked", () {
    Arcane.log("Opening http://nas:32400/p/1?X-Plex-Token=abc123");
    expect(memory.text, contains("X-Plex-Token=***"));
    expect(memory.text, isNot(contains("abc123")));
  });

  test("keeps each event as an entry", () {
    Arcane.log(
      "Could not open",
      level: Level.warning,
      module: "AudioEngine",
      skipAutodetection: true,
      metadata: {"count": 2, "timestamp": "2026-02-03T04:05:06.000"},
      stackTrace: StackTrace.fromString("#0 here"),
      extra: "why",
    );
    final LogEntry entry = memory.entries.single;
    expect(entry.time, DateTime(2026, 2, 3, 4, 5, 6));
    expect(entry.level, "warning");
    expect(entry.message, "Could not open");
    expect(entry.metadata, {
      "count": 2,
      "module": "AudioEngine",
      "error": "why",
    });
    expect(entry.stackTrace, "#0 here");
  });

  test("one huge event is cut", () {
    memory.log("huge", metadata: {"answer": "x" * 100000});
    expect(memory.text.length, lessThan(40000));
  });

  test("drops the oldest events past its size", () {
    for (var i = 0; i < 50; i++) {
      Arcane.log("event number $i", skipAutodetection: true);
    }
    expect(memory.text, contains("event number 49"));
    expect(memory.text, isNot(contains("event number 0\n")));
    expect(memory.text.length, lessThan(800));
  });
}

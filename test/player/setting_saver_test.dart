import "package:amped/src/player/setting_saver.dart";
import "package:amped_logging/amped_logging.dart";
import "package:amped_storage/amped_storage.dart";
import "package:flutter_test/flutter_test.dart";

import "failing_store.dart";

void main() {
  late MemoryInterface log;

  setUp(() async {
    log = MemoryInterface(now: DateTime.now);
    Arcane.logger.reset();
    await Arcane.logger.registerInterface(log);
  });

  tearDown(Arcane.logger.reset);

  test("a setting is written to the store", () async {
    final MemoryKeyValueStore store = MemoryKeyValueStore();

    SettingSaver(store: store, module: "Test").save(
      (store) => store.setBool("on", true),
      method: "turnOn",
    );
    await pumpEventQueue();

    expect(store.getBool("on"), isTrue);
    expect(log.entries, isEmpty);
  });

  test("a write that fails is logged, with what it means", () async {
    SettingSaver(store: FailingStore(), module: "Test").save(
      (store) => store.setBool("on", true),
      method: "turnOn",
    );
    await pumpEventQueue();

    expect(log.entries, hasLength(2));
    expect(log.entries.first.level, "warning");
    expect(log.entries.last.level, "debug");
    expect(log.entries.last.message, "The setting holds for this run only");
    expect(log.text, contains("the disk is full"));
    expect(log.text, contains("[Test][turnOn]"));
  });
}

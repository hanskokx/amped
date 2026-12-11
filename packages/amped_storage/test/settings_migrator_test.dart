import "package:amped_storage/amped_storage.dart";
import "package:flutter_test/flutter_test.dart";

class _Feature implements SettingsMigrations {
  _Feature(this.id, this.migrations);

  @override
  final String id;

  @override
  final List<SettingsMigration> migrations;
}

SettingsMigration _step(
  int version,
  List<String> log, {
  void Function(KeyValueStore store)? change,
  bool fails = false,
}) => SettingsMigration(
  version: version,
  name: "step $version",
  run: (store) {
    if (fails) throw StateError("step $version failed");
    log.add("$version");
    change?.call(store);
  },
);

void main() {
  late List<String> log;

  setUp(() => log = []);

  test("a first start saves the latest versions and runs nothing", () async {
    final store = MemoryKeyValueStore();
    final result = await SettingsMigrator([
      _Feature("a", [_step(1, log), _step(2, log)]),
    ]).run(store);

    expect(log, isEmpty);
    expect(result.ran, isEmpty);
    expect(SettingsMigrator.versionOf(store, "a"), 2);
  });

  test("settings saved before any step ran get every step, in order", () async {
    final store = MemoryKeyValueStore({"old": true});
    final result = await SettingsMigrator([
      _Feature("a", [_step(1, log), _step(2, log), _step(3, log)]),
    ]).run(store);

    expect(log, ["1", "2", "3"]);
    expect(result.ran, ["a/1 step 1", "a/2 step 2", "a/3 step 3"]);
    expect(result.succeeded, isTrue);
    expect(SettingsMigrator.versionOf(store, "a"), 3);
  });

  test("only the steps above the saved version run", () async {
    final store = MemoryKeyValueStore({
      "old": true,
      SettingsMigrator.versionKey("a"): 2,
    });
    await SettingsMigrator([
      _Feature("a", [_step(1, log), _step(2, log), _step(3, log)]),
    ]).run(store);

    expect(log, ["3"]);
    expect(SettingsMigrator.versionOf(store, "a"), 3);
  });

  test("a step changes the settings it is given", () async {
    final store = MemoryKeyValueStore({"old.key": "value"});
    await SettingsMigrator([
      _Feature("a", [
        SettingsMigration(
          version: 1,
          name: "rename",
          run: (store) async {
            await store.setString("new.key", store.getString("old.key")!);
            await store.remove("old.key");
          },
        ),
      ]),
    ]).run(store);

    expect(store.getString("new.key"), "value");
    expect(store.containsKey("old.key"), isFalse);
  });

  test("a second start runs nothing", () async {
    final store = MemoryKeyValueStore({"old": true});
    final migrator = SettingsMigrator([
      _Feature("a", [_step(1, log)]),
    ]);

    await migrator.run(store);
    final again = await migrator.run(store);

    expect(log, ["1"]);
    expect(again.ran, isEmpty);
  });

  test("a failing step stops its feature there, and is tried again", () async {
    final store = MemoryKeyValueStore({"old": true});
    final result = await SettingsMigrator([
      _Feature("a", [_step(1, log), _step(2, log, fails: true), _step(3, log)]),
    ]).run(store);

    expect(log, ["1"]);
    expect(result.succeeded, isFalse);
    expect(result.failures.keys, ["a"]);
    expect(result.failures["a"], isA<StateError>());
    expect(SettingsMigrator.versionOf(store, "a"), 1);

    final fixed = await SettingsMigrator([
      _Feature("a", [_step(1, log), _step(2, log), _step(3, log)]),
    ]).run(store);

    expect(log, ["1", "2", "3"]);
    expect(fixed.succeeded, isTrue);
    expect(SettingsMigrator.versionOf(store, "a"), 3);
  });

  test("a failing feature does not hold back the others", () async {
    final store = MemoryKeyValueStore({"old": true});
    final result = await SettingsMigrator([
      _Feature("a", [_step(1, log, fails: true)]),
      _Feature("b", [_step(1, log)]),
    ]).run(store);

    expect(log, ["1"]);
    expect(result.failures.keys, ["a"]);
    expect(result.ran, ["b/1 step 1"]);
    expect(SettingsMigrator.versionOf(store, "a"), 0);
    expect(SettingsMigrator.versionOf(store, "b"), 1);
  });

  test("settings saved by a newer release are left alone", () async {
    final store = MemoryKeyValueStore({
      "old": true,
      SettingsMigrator.versionKey("a"): 5,
    });
    await SettingsMigrator([
      _Feature("a", [_step(1, log), _step(2, log)]),
    ]).run(store);

    expect(log, isEmpty);
    expect(SettingsMigrator.versionOf(store, "a"), 5);
  });

  test("features count their versions apart", () async {
    final store = MemoryKeyValueStore({"old": true});
    await SettingsMigrator([
      _Feature("a", [_step(1, log), _step(2, log)]),
      _Feature("b", [_step(1, log)]),
    ]).run(store);

    expect(SettingsMigrator.versionOf(store, "a"), 2);
    expect(SettingsMigrator.versionOf(store, "b"), 1);
  });

  test("a feature added later runs its steps on settings that exist", () async {
    final store = MemoryKeyValueStore({
      "old": true,
      SettingsMigrator.versionKey("a"): 1,
    });
    await SettingsMigrator([
      _Feature("a", [_step(1, log)]),
      _Feature("new", [_step(1, log)]),
    ]).run(store);

    expect(log, ["1"]);
    expect(SettingsMigrator.versionOf(store, "new"), 1);
  });

  test("a feature without steps saves nothing", () async {
    final store = MemoryKeyValueStore({"old": true});
    await SettingsMigrator([_Feature("a", const [])]).run(store);

    expect(store.containsKey(SettingsMigrator.versionKey("a")), isFalse);
  });

  group("checking the steps", () {
    test("versions must count up from 1 without gaps", () {
      expect(
        () => SettingsMigrator([
          _Feature("a", [_step(2, log)]),
        ]),
        throwsArgumentError,
      );
      expect(
        () => SettingsMigrator([
          _Feature("a", [_step(1, log), _step(3, log)]),
        ]),
        throwsArgumentError,
      );
      expect(
        () => SettingsMigrator([
          _Feature("a", [_step(1, log), _step(1, log)]),
        ]),
        throwsArgumentError,
      );
    });

    test("two features can't share an id", () {
      expect(
        () => SettingsMigrator([
          _Feature("a", [_step(1, log)]),
          _Feature("a", [_step(1, log)]),
        ]),
        throwsArgumentError,
      );
    });
  });
}

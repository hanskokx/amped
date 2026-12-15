import "package:amped/src/mobile/background_refresh.dart";
import "package:amped_library/amped_library.dart";
import "package:flutter_test/flutter_test.dart";

RemoteSourceConfig _source(SourceSettings settings) => RemoteSourceConfig(
  id: "a",
  type: RemoteSourceType.podcast,
  name: "n",
  server: "s",
  user: "u",
  settings: settings,
);

class _Manager implements LibrarySourceManager {
  _Manager({this.failure});

  final Exception? failure;
  final List<String> calls = [];

  @override
  Future<void> restore() async => calls.add("restore");

  @override
  Future<int> refreshDue({DateTime? now}) async {
    calls.add("refreshDue");
    if (failure case final Exception error) throw error;
    return 0;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  group("BackgroundRefresh.frequencyFor", () {
    test("is the usual 15 minutes by default", () {
      expect(
        BackgroundRefresh.frequencyFor([_source(const SourceSettings())]),
        const Duration(minutes: 15),
      );
    });

    test(
      "follows the shortest interval, but not below what the system allows",
      () {
        expect(
          BackgroundRefresh.frequencyFor([
            _source(const SourceSettings(refreshEvery: Duration(hours: 6))),
            _source(const SourceSettings(refreshEvery: Duration(hours: 2))),
          ]),
          const Duration(hours: 2),
        );
        expect(
          BackgroundRefresh.frequencyFor([
            _source(const SourceSettings(refreshEvery: Duration(minutes: 5))),
          ]),
          SourceSettings.shortestBackground,
        );
      },
    );

    test("is null when nothing is refreshed in the background", () {
      expect(BackgroundRefresh.frequencyFor(const []), isNull);
      expect(
        BackgroundRefresh.frequencyFor([
          _source(const SourceSettings(refreshInBackground: false)),
          _source(const SourceSettings.music()),
        ]),
        isNull,
      );
    });
  });

  test("the offered intervals include the suggested ones", () {
    expect(
      SourceSettings.intervals,
      containsAll([
        const Duration(minutes: 15),
        const Duration(hours: 1),
        const Duration(hours: 2),
        const Duration(hours: 6),
        const Duration(hours: 12),
        const Duration(days: 1),
      ]),
    );
    expect(const SourceSettings().refreshEvery, const Duration(minutes: 15));
    expect(const SourceSettings().refreshInBackground, isTrue);
  });

  test("settings saved with the one refresh switch keep its meaning", () {
    const usual = SourceSettings();
    final on = SourceSettings.fromJson({
      "refresh": true,
    }, const SourceSettings.music());
    expect(on.refreshAtStartup, isTrue);
    expect(on.refreshWhileRunning, isTrue);
    expect(on.refreshInBackground, isFalse);
    final off = SourceSettings.fromJson({"refresh": false}, usual);
    expect(off.refreshAtStartup, isFalse);
    expect(off.refreshWhileRunning, isFalse);
    const saved = SourceSettings(refreshWhileRunning: false);
    expect(SourceSettings.fromJson(saved.toJson(), usual), saved);
  });

  group("a wake-up", () {
    test("restores the sources and refreshes those that are due", () async {
      final manager = _Manager();
      expect(await BackgroundRefresh.run(manager: manager), isTrue);
      expect(manager.calls, ["restore", "refreshDue"]);
    });

    test("that fails asks the system to try again later", () async {
      final manager = _Manager(failure: Exception("offline"));
      expect(await BackgroundRefresh.run(manager: manager), isFalse);
    });
  });

  test("a desktop is never woken up", () async {
    expect(BackgroundRefresh.supported, isFalse);
    await BackgroundRefresh.initialize();
    await BackgroundRefresh.schedule([_source(const SourceSettings())]);
  });
}

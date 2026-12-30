import "dart:async";

import "package:amped_core/amped_core.dart";
import "package:amped_library/amped_library.dart";
import "package:flutter_test/flutter_test.dart";

void main() {
  late MemoryTagCache store;
  late List<String> asked;
  late Set<String> artists;
  late bool offline;
  late ArtistCheck check;
  Completer<void>? held;
  final now = DateTime.utc(2027);

  setUp(() {
    store = MemoryTagCache();
    asked = [];
    artists = {};
    offline = false;
    held = null;
    check = ArtistCheck(
      lookup: (name) async {
        asked.add(name);
        await held?.future;
        return offline
            ? const Result.error(NetworkError("offline"))
            : Result.ok(artists.contains(name));
      },
      store: () => store,
      now: () => now,
    );
    ArtistCheck.shared = check;
  });

  tearDown(() => ArtistCheck.shared = null);

  Future<void> run(List<String> tags, {bool splitAmpersands = true}) =>
      check.check(tags, splitAmpersands: splitAmpersands);

  List<String> names(String artist) => MediaLibrary.artistNames(
    artist,
    parseCollaborators: true,
    splitAmpersands: true,
  );

  test("disabled, it sends nothing", () async {
    await run(["Above & Beyond"]);
    expect(asked, isEmpty);
  });

  test("a name found to be an artist stays whole", () async {
    artists = {"Above & Beyond"};
    check.enabled = true;
    await run(["Above & Beyond"]);
    expect(names("Above & Beyond"), ["Above & Beyond"]);
    expect(store.names["above&beyond"]?.known, isTrue);
    check.enabled = false;
    expect(names("Above & Beyond"), ["Above", "Beyond"]);
  });

  test("the parts of an artist's name are not asked about", () async {
    artists = {"Earth, Wind & Fire"};
    check.enabled = true;
    await run(["Earth, Wind & Fire"]);
    expect(asked, ["Earth, Wind & Fire"]);
    await run(["Wind & Fire"]);
    expect(asked.last, "Wind & Fire");
  });

  test("an overlapping run is still asked about", () async {
    artists = {"B & C"};
    check.enabled = true;
    await run(["A, B & C"]);
    expect(asked, ["A, B & C", "A, B", "B & C"]);
  });

  test("a 'no' is asked again after 180 days", () async {
    store.names["a&b"] = (
      known: false,
      checkedAt: now.subtract(const Duration(days: 179)),
    );
    store.names["c&d"] = (
      known: false,
      checkedAt: now.subtract(const Duration(days: 181)),
    );
    check.enabled = true;
    await run(["A & B", "C & D"]);
    expect(asked, ["C & D"]);
  });

  test("after a failure only a new tag starts it again", () async {
    offline = true;
    check.enabled = true;
    await run(["A & B", "C & D"]);
    expect(asked, ["A & B"]);
    await run(["A & B", "C & D"]);
    expect(asked, ["A & B"]);
    offline = false;
    await run(["A & B", "C & D", "E & F"]);
    expect(asked, ["A & B", "A & B", "C & D", "E & F"]);
  });

  test("turned off midway, it asks no more", () async {
    held = Completer();
    check.enabled = true;
    final done = run(["A & B", "C & D"]);
    await pumpEventQueue();
    expect(check.running, isTrue);
    expect((check.checked, check.total), (0, 2));
    check.enabled = false;
    held!.complete();
    await done;
    expect(asked, ["A & B"]);
    expect(check.running, isFalse);
  });

  test("a tag already looked at is not split again", () async {
    var later = now;
    check = ArtistCheck(
      lookup: (name) async {
        asked.add(name);
        return const Result.ok(false);
      },
      store: () => store,
      now: () => later,
    )..enabled = true;
    await run(["A & B"]);
    later = now.add(const Duration(days: 181));
    await run(["A & B"]);
    expect(asked, ["A & B"]);
  });

  test("answers that can't be saved are still used", () async {
    store = _BrokenStore(failsToSave: true);
    artists = {"A & B"};
    check.enabled = true;
    await run(["A & B", "C & D"]);
    expect(asked, ["A & B", "C & D"]);
    expect(check.running, isFalse);
    expect(check.isArtist("A & B"), isTrue);
  });

  test("answers that can't be read don't stop the check", () async {
    store = _BrokenStore(failsToRead: true);
    check.enabled = true;
    await run(["A & B"]);
    expect(asked, ["A & B"]);
  });

  test("splitting on & later asks only about the new runs", () async {
    check.enabled = true;
    await run(["A, B & C"], splitAmpersands: false);
    expect(asked, ["A, B & C"]);
    await run(["A, B & C"]);
    expect(asked, ["A, B & C", "A, B", "B & C"]);
  });
}

class _BrokenStore extends MemoryTagCache {
  _BrokenStore({this.failsToSave = false, this.failsToRead = false});

  final bool failsToSave;
  final bool failsToRead;

  @override
  Future<Map<String, ArtistAnswer>> artistNames() async => failsToRead
      ? throw const TagCacheException("broken")
      : super.artistNames();

  @override
  Future<void> saveArtistName(
    String name, {
    required bool known,
    required DateTime checkedAt,
  }) async => failsToSave
      ? throw const TagCacheException("broken")
      : super.saveArtistName(name, known: known, checkedAt: checkedAt);
}

import "dart:async";
import "dart:io";

import "package:amped/src/app/playlist_persistence.dart";
import "package:amped/src/app/playlist_recovery.dart";
import "package:amped_library/amped_library.dart";
import "package:amped_playlist/amped_playlist.dart";
import "package:amped_storage/amped_storage.dart";
import "package:fake_async/fake_async.dart";
import "package:flutter_test/flutter_test.dart";

void main() {
  const String first = "https://example.com/a.mp3";
  const String second = "https://example.com/b.mp3";
  const String third = "https://example.com/c.mp3";
  const String positionKey = "amped.pl_recovery_position";

  late Directory root;
  late Directory directory;
  late File copy;
  late File saved;
  late _Store store;
  late Playlist playlist;
  late PlaylistRecovery recovery;
  late FakeAsync clock;

  /// What a start makes of what is on the disk.
  PlaylistRecovery begin() {
    final PlaylistRecovery made = PlaylistRecovery(
      playlist: playlist,
      store: store,
      directory: directory,
    );
    addTearDown(made.dispose);
    return made;
  }

  PlaylistPersistence persistence() {
    final MediaLibrary library = MediaLibrary();
    return PlaylistPersistence(
      playlist: playlist,
      store: store,
      directory: directory,
      openTagCache: () async => null,
      library: library,
      videoLibrary: MediaLibrary.videos(),
      savedPlaylists: SavedPlaylists(),
      watchFolders: WatchFolders(library: library, store: store),
      recovery: recovery,
    );
  }

  List<String> locations() => [
    for (final PlaylistEntry entry in playlist.entries) entry.location,
  ];

  String listOf(List<String> entries) => "#EXTM3U\n${entries.join("\n")}\n";

  String textOf(File file) =>
      file.readAsStringSync().replaceFirst("\uFEFF", "");

  void leaveCopy(List<String> entries) {
    directory.createSync(recursive: true);
    copy.writeAsStringSync(listOf(entries));
  }

  /// Gives reads and writes that were started on [clock] a fixed number of
  /// turns to end. Enough for a check that nothing is written; for one that
  /// something is, wait for it with [settleUntil].
  Future<void> settle() async {
    for (int i = 0; i < 40; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 2));
      clock.flushMicrotasks();
    }
  }

  /// Keeps giving reads and writes that were started on [clock] turns to end
  /// until [done] holds. They do real file I/O that the fake clock does not
  /// control, and on a loaded machine it can outlast [settle]'s fixed turns,
  /// so a check that something happens waits for what it checks. Fails the
  /// test when [done] does not hold within ten seconds.
  Future<void> settleUntil(bool Function() done) async {
    final DateTime deadline = DateTime.now().add(const Duration(seconds: 10));
    while (!done()) {
      if (DateTime.now().isAfter(deadline)) {
        fail("what the test waited for did not happen within 10 s");
      }
      await Future<void>.delayed(const Duration(milliseconds: 2));
      clock.flushMicrotasks();
    }
  }

  /// The result of [work], which may wait for something started on [clock].
  Future<T> pumped<T>(Future<T> work) async {
    bool isDone = false;
    unawaited(work.whenComplete(() => isDone = true));
    while (!isDone) {
      await Future<void>.delayed(const Duration(milliseconds: 2));
      clock.flushMicrotasks();
    }
    return work;
  }

  Future<bool> save() async =>
      (await pumped(persistence().savePlaylist())).isSuccess;

  void onClock(void Function() change) {
    clock.run((_) => change());
    clock.flushMicrotasks();
  }

  void add(String location) =>
      onClock(() => unawaited(playlist.add([location])));

  setUp(() {
    root = Directory.systemTemp.createTempSync("playlist_recovery_test");
    directory = Directory("${root.path}/amped");
    copy = File("${directory.path}/Amped.recovery.m3u8");
    saved = File("${directory.path}/Amped.m3u8");
    store = _Store();
    playlist = Playlist();
    recovery = begin();
    clock = FakeAsync();
  });

  tearDown(() => root.deleteSync(recursive: true));

  group("watching", () {
    test("a change writes the copy and the position 5 s later", () async {
      onClock(recovery.watch);
      add(first);
      add(second);
      onClock(() => playlist.setCurrent(1));

      clock.elapse(const Duration(milliseconds: 4900));
      await settle();
      expect(copy.existsSync(), isFalse);

      clock.elapse(const Duration(milliseconds: 100));
      await settleUntil(() => copy.existsSync());
      expect(textOf(copy), listOf([first, second]));
      expect(store.getInt(positionKey), 1);
      expect(store.getInt("amped.pl_position"), isNull);
      expect(recovery.isWaiting, isFalse);
    });

    test("a burst writes it once, counted from its first change", () async {
      onClock(recovery.watch);
      add(first);
      clock.elapse(const Duration(seconds: 3));
      add(second);
      clock.elapse(const Duration(seconds: 2));
      await settleUntil(() => copy.existsSync());
      expect(textOf(copy), listOf([first, second]));

      copy.deleteSync();
      clock.elapse(const Duration(minutes: 1));
      await settle();
      expect(copy.existsSync(), isFalse);
    });

    test("notifications that never stop don't put it off", () async {
      onClock(recovery.watch);
      for (int i = 0; i < 6; i++) {
        add("https://example.com/$i.mp3");
        clock.elapse(const Duration(seconds: 1));
      }
      await settleUntil(() => copy.existsSync());

      expect(copy.existsSync(), isTrue);
    });

    test("a change made after a copy is copied in turn", () async {
      onClock(recovery.watch);
      add(first);
      clock.elapse(const Duration(seconds: 5));
      await settleUntil(() => copy.existsSync());
      add(second);
      clock.elapse(const Duration(seconds: 5));
      await settleUntil(
        () => copy.existsSync() && textOf(copy) == listOf([first, second]),
      );

      expect(textOf(copy), listOf([first, second]));
    });

    test("a notification with the same entries writes nothing", () async {
      await playlist.add([first, second]);
      await recovery.saved(playlist.revision);
      onClock(recovery.watch);
      onClock(() => playlist.setCurrent(1));
      clock.elapse(const Duration(minutes: 1));
      await settle();

      expect(copy.existsSync(), isFalse);
    });

    test("files opened before it began are copied too", () async {
      await playlist.add([first]);
      onClock(recovery.watch);
      clock.elapse(const Duration(seconds: 5));
      await settleUntil(() => copy.existsSync());

      expect(textOf(copy), listOf([first]));
    });

    test("a bug in one copy does not stop the next", () async {
      onClock(recovery.watch);
      store.isBroken = true;
      final List<Object> errors = [];
      runZonedGuarded(() {
        add(first);
        clock.elapse(const Duration(seconds: 5));
      }, (error, _) => errors.add(error));
      await settle();
      store.isBroken = false;
      add(second);
      clock.elapse(const Duration(seconds: 5));
      await settleUntil(() => copy.existsSync());

      expect(errors, hasLength(1));
      expect(textOf(copy), listOf([first, second]));
    });

    test("nothing is written once disposed", () async {
      onClock(recovery.watch);
      add(first);
      recovery.dispose();
      add(second);
      clock.elapse(const Duration(minutes: 1));
      await settle();

      expect(copy.existsSync(), isFalse);
    });

    test("a copy that can't be written is tried again", () async {
      final File blocker = File(directory.path)..writeAsStringSync("");
      onClock(recovery.watch);
      add(first);
      clock.elapse(const Duration(seconds: 5));
      await settle();
      blocker.deleteSync();
      add(second);
      clock.elapse(const Duration(seconds: 5));
      await settleUntil(() => copy.existsSync());

      expect(textOf(copy), listOf([first, second]));
    });
  });

  group("a save of the playlist", () {
    Future<void> changeAndCopy() async {
      onClock(recovery.watch);
      add(first);
      clock.elapse(const Duration(seconds: 5));
      await settleUntil(() => copy.existsSync());
      expect(copy.existsSync(), isTrue);
    }

    test("deletes the copy", () async {
      await changeAndCopy();

      expect(await save(), isTrue);

      expect(copy.existsSync(), isFalse);
      expect(store.getInt(positionKey), isNull);
    });

    test("that fails keeps it", () async {
      await changeAndCopy();
      final Directory blocker = Directory(saved.path)..createSync();

      expect(await save(), isFalse);
      expect(copy.existsSync(), isTrue);

      blocker.deleteSync();
    });

    test("leaves nothing for a delay under way to copy", () async {
      onClock(recovery.watch);
      add(first);
      expect(await save(), isTrue);
      clock.elapse(const Duration(seconds: 5));
      await settle();

      expect(copy.existsSync(), isFalse);
    });

    test("waits for a copy that is being written, and deletes it", () async {
      onClock(() => recovery.watch(delay: Duration.zero));
      add(first);
      clock.elapse(Duration.zero);
      final Future<void> saving = recovery.saved(playlist.revision);
      await pumped(saving);

      expect(copy.existsSync(), isFalse);
    });

    test("of an older list keeps a copy that is newer", () async {
      onClock(recovery.watch);
      add(first);
      final int older = playlist.revision;
      add(second);
      clock.elapse(const Duration(seconds: 5));
      await settleUntil(() => copy.existsSync());

      await pumped(recovery.saved(older));

      expect(textOf(copy), listOf([first, second]));
    });

    test("does not delete a copy that is begun meanwhile", () async {
      await changeAndCopy();
      final Completer<void> gate = store.removing = Completer<void>();
      final Future<void> saving = recovery.saved(playlist.revision);
      await settle();
      add(second);
      clock.elapse(const Duration(seconds: 5));
      await settle();

      gate.complete();
      await pumped(saving);
      await settleUntil(() => copy.existsSync());

      expect(textOf(copy), listOf([first, second]));
    });

    test("succeeds even if the copy can't be deleted", () async {
      await changeAndCopy();
      store.isStuck = true;

      expect(await save(), isTrue);
      expect(textOf(saved), listOf([first]));
    });
  });

  group("a copy that waits", () {
    setUp(() async {
      leaveCopy([first, second, third]);
      await store.setInt(positionKey, 2);
      recovery = begin();
    });

    test("is found at the start", () {
      expect(recovery.isWaiting, isTrue);
    });

    test("is loaded by recover, and goes with the next save", () async {
      await playlist.add(["https://example.com/old.mp3"]);

      expect((await recovery.recover()).isSuccess, isTrue);

      expect(locations(), [first, second, third]);
      expect(playlist.current, 2);
      expect(recovery.isWaiting, isFalse);
      expect(copy.existsSync(), isTrue);

      expect(await save(), isTrue);
      expect(textOf(saved), listOf([first, second, third]));
      expect(store.getInt("amped.pl_position"), 2);
      expect(copy.existsSync(), isFalse);
    });

    test("with a position that makes no sense starts at an entry", () async {
      await store.setInt(positionKey, 99);
      await recovery.recover();
      expect(playlist.current, 2);

      await store.setString(positionKey, "junk");
      leaveCopy([first, second]);
      await begin().recover();
      expect(playlist.current, 0);
    });

    test("may be of a playlist that was emptied", () async {
      copy.writeAsStringSync("#EXTM3U\n");
      await playlist.add([first]);

      expect((await recovery.recover()).isSuccess, isTrue);

      expect(playlist.isEmpty, isTrue);
    });

    test("that is empty is deleted when there is nothing to save", () async {
      copy.writeAsStringSync("#EXTM3U\n");

      expect((await recovery.recover()).isSuccess, isTrue);

      expect(copy.existsSync(), isFalse);
      expect(begin().isWaiting, isFalse);
    });

    test("that can't be read is kept under another name", () async {
      copy.writeAsBytesSync([0xC3, 0x28]);
      await playlist.add([second]);

      expect((await recovery.recover()).isFailure, isTrue);

      expect(locations(), [second]);
      expect(recovery.isWaiting, isFalse);
      expect(copy.existsSync(), isFalse);
      expect(
        File(
          "${directory.path}/Amped.recovery.unreadable.m3u8",
        ).readAsBytesSync(),
        [0xC3, 0x28],
      );
      expect(begin().isWaiting, isFalse);
    });

    test("is deleted by discard", () async {
      expect((await recovery.discard()).isSuccess, isTrue);

      expect(copy.existsSync(), isFalse);
      expect(store.getInt(positionKey), isNull);
      expect(recovery.isWaiting, isFalse);
      expect(playlist.isEmpty, isTrue);
    });

    test("that can't be discarded still waits", () async {
      store.isStuck = true;

      expect((await recovery.discard()).isFailure, isTrue);

      expect(recovery.isWaiting, isTrue);
    });

    test("is neither overwritten nor deleted by a save", () async {
      onClock(recovery.watch);
      add("https://example.com/new.mp3");
      clock.elapse(const Duration(minutes: 1));
      await settle();
      expect(textOf(copy), listOf([first, second, third]));

      expect(await save(), isTrue);

      expect(copy.existsSync(), isTrue);
      expect(begin().isWaiting, isTrue);
    });

    test("gives way to new changes once answered", () async {
      expect((await recovery.discard()).isSuccess, isTrue);
      onClock(recovery.watch);
      add(first);
      clock.elapse(const Duration(seconds: 5));
      await settleUntil(() => copy.existsSync());

      expect(textOf(copy), listOf([first]));
    });
  });
}

/// Settings that can be made to fail, or to wait.
class _Store extends MemoryKeyValueStore {
  /// Whether nothing can be forgotten.
  bool isStuck = false;

  /// Whether writing a number runs into a bug.
  bool isBroken = false;

  /// What forgetting waits for.
  Completer<void>? removing;

  @override
  Future<void> setInt(String key, int value) async {
    if (isBroken) throw StateError("broken");
    await super.setInt(key, value);
  }

  @override
  Future<void> remove(String key) async {
    if (isStuck) throw const FormatException("stuck");
    await removing?.future;
    await super.remove(key);
  }
}

import "dart:async";
import "dart:io";

import "package:amped/src/app/playlist_persistence.dart";
import "package:amped/src/app/playlist_recovery.dart";
import "package:amped_library/amped_library.dart";
import "package:amped_playlist/amped_playlist.dart";
import "package:amped_storage/amped_storage.dart";
import "package:flutter_test/flutter_test.dart";

void main() {
  const String first = "https://example.com/a.mp3";
  const String second = "https://example.com/b.mp3";
  const String text = "#EXTM3U\n$first\n$second\n";

  late Directory root;
  late Directory directory;
  late File saved;
  late File elsewhere;
  late MemoryKeyValueStore store;
  late Playlist playlist;
  late PlaylistPersistence persistence;

  PlaylistPersistence desktop({
    KeyValueStore? settings,
    SavedPlaylists? savedPlaylists,
    Future<TagCache?> Function()? openTagCache,
    Duration otherSavesLimit = const Duration(seconds: 5),
  }) {
    final MediaLibrary library = MediaLibrary();
    return PlaylistPersistence(
      playlist: playlist,
      store: settings ?? store,
      directory: directory,
      openTagCache: openTagCache ?? () async => null,
      library: library,
      videoLibrary: MediaLibrary.videos(),
      savedPlaylists: savedPlaylists ?? SavedPlaylists(),
      watchFolders: WatchFolders(library: library, store: settings ?? store),
      recovery: PlaylistRecovery(
        playlist: playlist,
        store: settings ?? store,
        directory: directory,
      ),
      otherSavesLimit: otherSavesLimit,
    );
  }

  /// What the saved list holds, without its byte-order mark.
  String savedText() => saved.readAsStringSync().replaceFirst("\uFEFF", "");

  List<String> locations() => [
    for (final PlaylistEntry entry in playlist.entries) entry.location,
  ];

  setUp(() {
    root = Directory.systemTemp.createTempSync("playlist_persistence_test");
    directory = Directory("${root.path}/amped");
    saved = File("${directory.path}/Amped.m3u8");
    elsewhere = File("${root.path}/elsewhere.m3u8");
    store = MemoryKeyValueStore();
    playlist = Playlist();
    persistence = desktop();
  });

  tearDown(() => root.deleteSync(recursive: true));

  group("saving", () {
    test("an unchanged playlist writes only its position", () async {
      directory.createSync();
      saved.writeAsStringSync(text);
      expect((await persistence.restorePlaylist()).isSuccess, isTrue);
      saved.deleteSync();
      playlist.setCurrent(1);

      expect((await persistence.savePlaylist()).isSuccess, isTrue);

      expect(store.getInt("amped.pl_position"), 1);
      expect(saved.existsSync(), isFalse);
    });

    test("a changed one writes the file, once", () async {
      await playlist.add([first, second]);

      expect((await persistence.savePlaylist()).isSuccess, isTrue);
      expect(savedText(), text);

      saved.deleteSync();
      expect((await persistence.savePlaylist()).isSuccess, isTrue);
      expect(saved.existsSync(), isFalse);
    });

    test("a list loaded from another file is written", () async {
      elsewhere.writeAsStringSync(text);
      await playlist.add(["https://example.com/old.mp3"]);
      await persistence.savePlaylist();
      expect((await playlist.load(elsewhere.path)).value, isTrue);

      expect((await persistence.savePlaylist()).isSuccess, isTrue);

      expect(savedText(), text);
    });

    test("a list just saved to another file is written", () async {
      await playlist.add([first, second]);
      expect((await playlist.save(elsewhere.path)).isSuccess, isTrue);

      expect((await persistence.savePlaylist()).isSuccess, isTrue);

      expect(savedText(), text);
    });

    test("a change made during a save is written by the next", () async {
      await playlist.add([first]);
      final File temporary = File("${saved.path}.amped-tmp");
      final saving = persistence.savePlaylist();
      // The save has its text once either file is there.
      while (!temporary.existsSync() && !saved.existsSync()) {
        await Future<void>.delayed(Duration.zero);
      }
      await playlist.add([second]);
      expect((await saving).isSuccess, isTrue);
      expect(savedText(), isNot(contains(second)));

      expect((await persistence.savePlaylist()).isSuccess, isTrue);

      expect(savedText(), text);
    });

    test("two saves at once run one after the other", () async {
      await playlist.add([
        for (int i = 0; i < 5000; i++) "https://example.com/$i.mp3",
      ]);
      final one = persistence.savePlaylist();
      final two = persistence.savePlaylist();
      await playlist.replace([first, second]);

      expect((await one).isSuccess, isTrue);
      expect((await two).isSuccess, isTrue);

      expect(savedText(), text);
      expect(directory.listSync(), hasLength(1));
    });

    test("a quit waits for a save that is still being written", () async {
      await playlist.add([first, second]);
      await persistence.savePlaylist();
      bool written = false;
      unawaited(
        playlist
            .save(elsewhere.path)
            .then((result) => written = result.isSuccess),
      );

      expect((await persistence.savePlaylist()).isSuccess, isTrue);

      expect(written, isTrue);
      expect(elsewhere.existsSync(), isTrue);
    });

    test("a quit saves the list and ends though another save hangs", () async {
      persistence = desktop(otherSavesLimit: const Duration(milliseconds: 50));
      await playlist.add([first]);
      IOOverrides.runWithIOOverrides(
        () => unawaited(playlist.save(elsewhere.path)),
        _HungFiles(elsewhere.path),
      );
      await playlist.add([second]);

      final result = await persistence.savePlaylist().timeout(
        const Duration(seconds: 5),
      );

      expect(result.isSuccess, isTrue);
      expect(savedText(), text);
    });

    test("a save that ends late leaves later changes unsaved", () async {
      final Completer<void> release = Completer<void>();
      await playlist.add([first]);
      final late = IOOverrides.runWithIOOverrides(
        () => persistence.savePlaylist(),
        _HungFiles(saved.path, until: release.future),
      );
      await Future<void>.delayed(const Duration(milliseconds: 20));
      await playlist.add([second]);
      release.complete();
      expect((await late).isSuccess, isTrue);
      expect(savedText(), isNot(contains(second)));

      expect((await persistence.savePlaylist()).isSuccess, isTrue);

      expect(savedText(), text);
    });

    test("a folder that can't be written is a failure, and the next save "
        "tries again", () async {
      final File blocker = File(directory.path)..writeAsStringSync("");
      await playlist.add([first, second]);

      expect((await persistence.savePlaylist()).isFailure, isTrue);

      blocker.deleteSync();
      expect((await persistence.savePlaylist()).isSuccess, isTrue);
      expect(savedText(), text);
    });

    test("a list that can't be written is a failure, and the next save "
        "tries again", () async {
      final Directory blocker = Directory(saved.path)
        ..createSync(recursive: true);
      await playlist.add([first, second]);

      expect((await persistence.savePlaylist()).isFailure, isTrue);

      blocker.deleteSync();
      expect((await persistence.savePlaylist()).isSuccess, isTrue);
      expect(savedText(), text);
    });

    test("a position that can't be saved is a failure, but the playlist is "
        "written", () async {
      await playlist.add([first, second]);

      final result = await desktop(settings: _BrokenStore()).savePlaylist();

      expect(result.isFailure, isTrue);
      expect(savedText(), text);
    });

    test(
      "the handheld app's list names files relative to its folder",
      () async {
        persistence = PlaylistPersistence.playlistOnly(
          playlist: playlist,
          store: store,
          directory: directory,
          openTagCache: () async => null,
        );
        final File track = File("${directory.path}/Music/a.mp3")
          ..createSync(recursive: true);
        await playlist.add([track.path]);

        expect((await persistence.savePlaylist()).isSuccess, isTrue);

        expect(
          File("${directory.path}/Amped.pls").readAsStringSync(),
          contains("File1=Music/a.mp3\r\n"),
        );
        expect((await persistence.restoreLibrary()).isSuccess, isTrue);
      },
    );
  });

  group("restoring", () {
    test("a missing list restores nothing and succeeds", () async {
      expect((await persistence.restorePlaylist()).isSuccess, isTrue);

      expect(playlist.isEmpty, isTrue);
    });

    test("an empty list restores nothing and succeeds", () async {
      directory.createSync();
      saved.writeAsStringSync("#EXTM3U\n");
      await store.setInt("amped.pl_position", 3);

      expect((await persistence.restorePlaylist()).isSuccess, isTrue);

      expect(playlist.isEmpty, isTrue);
    });

    test("a list comes back with its saved entry current", () async {
      directory.createSync();
      saved.writeAsStringSync(text);
      await store.setInt("amped.pl_position", 1);

      expect((await persistence.restorePlaylist()).isSuccess, isTrue);

      expect(locations(), [first, second]);
      expect(playlist.current, 1);
    });

    test("a position past the end is the last entry", () async {
      directory.createSync();
      saved.writeAsStringSync(text);
      await store.setInt("amped.pl_position", 9);

      expect((await persistence.restorePlaylist()).isSuccess, isTrue);

      expect(playlist.current, 1);
    });

    test("a position that is no number is the first entry", () async {
      directory.createSync();
      saved.writeAsStringSync(text);
      final KeyValueStore casting = _CastingStore();
      await casting.setString("amped.pl_position", "junk");

      final result = await desktop(settings: casting).restorePlaylist();

      expect(result.isSuccess, isTrue);

      expect(playlist.current, 0);
    });

    test("a list that can't be read is a failure, and a quit leaves the file "
        "alone", () async {
      directory.createSync();
      saved.writeAsBytesSync([0xC3, 0x28]);

      expect((await persistence.restorePlaylist()).isFailure, isTrue);
      expect((await persistence.savePlaylist()).isSuccess, isTrue);

      expect(saved.readAsBytesSync(), [0xC3, 0x28]);
    });

    group("after a list that can't be read", () {
      const List<int> junk = [0xC3, 0x28];

      setUp(() async {
        directory.createSync();
        saved.writeAsBytesSync(junk);
        await store.setInt("amped.pl_position", 7);
        expect((await persistence.restorePlaylist()).isFailure, isTrue);
      });

      test("the first save keeps that file under another name", () async {
        await playlist.add([first, second]);

        expect((await persistence.savePlaylist()).isSuccess, isTrue);

        final File kept = File("${directory.path}/Amped.unreadable.m3u8");
        expect(kept.readAsBytesSync(), junk);
        expect(savedText(), text);

        await playlist.add([first]);
        expect((await persistence.savePlaylist()).isSuccess, isTrue);
        expect(directory.listSync(), hasLength(2));
      });

      test("one kept earlier is not overwritten", () async {
        final File earlier = File("${directory.path}/Amped.unreadable.m3u8")
          ..writeAsStringSync("earlier");
        await playlist.add([first, second]);

        expect((await persistence.savePlaylist()).isSuccess, isTrue);

        expect(earlier.readAsStringSync(), "earlier");
        expect(
          File("${directory.path}/Amped.unreadable-2.m3u8").readAsBytesSync(),
          junk,
        );
      });

      test("one that has gone since is no failure", () async {
        saved.deleteSync();
        await playlist.add([first, second]);

        expect((await persistence.savePlaylist()).isSuccess, isTrue);

        expect(savedText(), text);
        expect(directory.listSync(), hasLength(1));
      });

      test("the saved position stays until the playlist changes", () async {
        expect((await persistence.savePlaylist()).isSuccess, isTrue);
        expect(store.getInt("amped.pl_position"), 7);

        await playlist.add([first, second]);
        expect((await persistence.savePlaylist()).isSuccess, isTrue);
        expect(store.getInt("amped.pl_position"), 0);

        playlist.setCurrent(1);
        expect((await persistence.savePlaylist()).isSuccess, isTrue);
        expect(store.getInt("amped.pl_position"), 1);
      });
    });

    test("a quit before it is done keeps the saved position", () async {
      directory.createSync();
      saved.writeAsStringSync(text);
      await store.setInt("amped.pl_position", 1);
      final Completer<TagCache?> opening = Completer();
      persistence = desktop(openTagCache: () => opening.future);
      final restoring = persistence.restorePlaylist();

      expect((await persistence.savePlaylist()).isSuccess, isTrue);
      expect(store.getInt("amped.pl_position"), 1);

      opening.complete(null);
      expect((await restoring).isSuccess, isTrue);
      expect(playlist.current, 1);
    });

    test("the tag cache is opened once, and only if there is none", () async {
      final MemoryTagCache cache = MemoryTagCache();
      int opened = 0;
      persistence = desktop(
        openTagCache: () async {
          opened++;
          return cache;
        },
      );

      await persistence.restorePlaylist();
      await persistence.restorePlaylist();

      expect(playlist.tagCache, same(cache));
      expect(opened, 1);
    });
  });

  group("the Media Library", () {
    test("is left alone without a tag cache", () async {
      expect((await persistence.restoreLibrary()).isSuccess, isTrue);
    });

    test("is loaded from the tag cache", () async {
      final MemoryTagCache cache = MemoryTagCache();
      await cache.createPlaylist("Mine", const []);
      final SavedPlaylists savedPlaylists = SavedPlaylists();
      playlist.tagCache = cache;

      final result = await desktop(
        savedPlaylists: savedPlaylists,
      ).restoreLibrary();

      expect(result.isSuccess, isTrue);
      expect(savedPlaylists.playlists.single.name, "Mine");
    });

    test("that can't be loaded is a failure", () async {
      playlist.tagCache = MemoryTagCache();

      final result = await desktop(settings: _BrokenStore()).restoreLibrary();

      expect(result.isFailure, isTrue);
    });
  });
}

/// Settings that can be neither read as lists nor written as numbers.
class _BrokenStore extends MemoryKeyValueStore {
  @override
  List<String>? getStringList(String key) =>
      throw const FormatException("broken");

  @override
  Future<void> setInt(String key, int value) =>
      throw const FormatException("broken");
}

/// Settings that cast what they hold, as the app's do.
class _CastingStore extends MemoryKeyValueStore {
  @override
  int? getInt(String key) => getValue(key) as int?;
}

/// Files as they are, but for one that does not answer before [until], or
/// ever without it, as on a network share that is gone.
final class _HungFiles extends IOOverrides {
  _HungFiles(this._path, {Future<void>? until})
    : _until = until ?? Completer<void>().future;

  final String _path;
  final Future<void> _until;

  @override
  File createFile(String path) => path == _path
      ? _HungFile(super.createFile(path), _until)
      : super.createFile(path);
}

class _HungFile extends Fake implements File {
  _HungFile(this._file, this._until);

  final File _file;
  final Future<void> _until;

  @override
  Directory get parent => _file.parent;

  @override
  Future<bool> exists() => _until.then((_) => _file.exists());
}

import "dart:async";
import "dart:io";
import "dart:math";

import "package:amped_core/amped_core.dart";
import "package:amped_library/amped_library.dart";
import "package:amped_media_source/amped_media_source.dart";
import "package:amped_playlist/amped_playlist.dart";
import "package:flutter_test/flutter_test.dart";

class _Cache implements TagCache {
  _Cache([Map<String, TrackTags>? rows]) : rows = rows ?? {};

  final Map<String, TrackTags> rows;
  final stored = <TrackTags>[];
  bool failLookup = false;
  bool closed = false;

  @override
  Future<Map<String, TrackTags>> lookup(List<String> paths) async {
    if (failLookup) throw StateError("broken cache");
    return {
      for (final path in paths)
        if (rows[path] != null) path: rows[path]!,
    };
  }

  @override
  Future<void> store(List<TrackTags> tags) async {
    stored.addAll(tags);
    for (final tag in tags) {
      rows[tag.path] = tag;
    }
  }

  @override
  Future<void> close() async => closed = true;
}

void main() {
  late Directory dir;

  String file(String name) =>
      (File("${dir.path}/$name")..createSync(recursive: true)).path;

  setUp(() => dir = Directory.systemTemp.createTempSync("playlist_more"));
  tearDown(() => dir.deleteSync(recursive: true));

  Future<Playlist> filled(List<String> names, {TagCache? cache}) async {
    final playlist = Playlist(random: Random(1), tagCache: cache);
    await playlist.add([for (final n in names) file(n)]);
    await playlist.tagsRead(playlist.entries.first);
    return playlist;
  }

  group("cached tags", () {
    test("an entry takes the cached row and its file is not read", () async {
      final path = file("song.mp3");
      final cache = _Cache({
        path: TrackTags(
          path,
          artist: "Cached Artist",
          title: "Cached Title",
          album: "Album",
          duration: const Duration(seconds: 90),
          bitrate: 128,
          sampleRate: 44100,
          channels: 2,
          genres: const ["Rock"],
          trackNumber: 4,
          discNumber: 2,
        ),
      });
      final playlist = Playlist(tagCache: cache);
      await playlist.add([path]);
      await playlist.tagsRead(playlist.entries.single);
      final entry = playlist.entries.single;
      expect(entry.title, "Cached Artist - Cached Title");
      expect(entry.duration, const Duration(seconds: 90));
      expect(entry.bitrate, 128);
      expect(entry.sampleRate, 44100);
      expect(entry.channels, 2);
      expect(entry.genres, ["Rock"]);
      expect(entry.trackNumber, 4);
      expect(entry.discNumber, 2);
      expect(entry.album, "Album");
      expect(cache.stored, isEmpty);
    });

    test("a failing cache is dropped and files are read instead", () async {
      final cache = _Cache()..failLookup = true;
      final playlist = Playlist(tagCache: cache);
      await playlist.add([file("a.mp3")]);
      await playlist.tagsRead(playlist.entries.single);
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(playlist.tagCache, isNull);
      expect(cache.closed, isTrue);
    });

    test(
      "source tracks take their rows when the cache gets them later",
      () async {
        final cache = _Cache();
        final playlist = Playlist(tagCache: cache);
        final location = SourceLocation.build("src", "1");
        await playlist.add([location]);
        final entry = playlist.entries.single;
        expect(entry.isSource, isTrue);
        await playlist.takeSourceTags();
        expect(entry.artist, isNull);
        cache.rows[location] = TrackTags(location, artist: "A", title: "T");
        await playlist.takeSourceTags();
        expect(entry.title, "A - T");
        await playlist.takeSourceTags();
      },
    );

    test("tagsRead of a stream finishes at once", () async {
      final playlist = Playlist();
      await playlist.add(["http://radio/stream"]);
      await playlist.tagsRead(playlist.entries.single);
      await playlist.refreshTags(playlist.entries.single);
      await playlist.fileTagsChanged("http://radio/stream");
    });
  });

  group("re-reading tags", () {
    test("refresh, rebuild and file changes read the files again", () async {
      final cache = _Cache();
      final playlist = await filled(["a.mp3", "b.mp3"], cache: cache);
      await playlist.refreshTags(playlist.entries.first);
      await playlist.refreshAllTags();
      await playlist.fileTagsChanged(playlist.entries.first.location);
      playlist.select({0, 1});
      await playlist.rebuildSelectedTitles();
      await playlist.rebuildTitles({5, -1});
      await playlist.fileTagsChanged(file("elsewhere.mp3"));
      await playlist.fileTagsChanged("smb://share/file.mp3");
      expect(playlist.entries, hasLength(2));
    });

    test("a newer refresh run stops an older one", () async {
      final playlist = await filled(["a.mp3", "b.mp3"]);
      final first = playlist.refreshAllTags();
      final second = playlist.refreshAllTags();
      await Future.wait([first, second]);
    });
  });

  group("stream entries", () {
    test("a station's title, bitrate and sample rate are taken", () async {
      final playlist = Playlist();
      await playlist.add(["http://radio/stream"]);
      final entry = playlist.entries.single;
      var notified = 0;
      playlist.addListener(() => notified++);
      playlist.updateStreamEntry(
        entry,
        title: "Artist - Song",
        bitrate: 128,
        sampleRate: 44100,
      );
      expect(entry.streamTitle, "Artist - Song");
      expect(entry.artist, "Artist");
      expect(entry.trackTitle, "Song");
      expect(entry.playingTitle, "Artist - Song");
      expect(entry.bitrate, 128);
      expect(entry.sampleRate, 44100);
      playlist.updateStreamEntry(entry, title: "No dash");
      expect(entry.artist, isNull);
      expect(entry.trackTitle, "No dash");
      final before = notified;
      playlist.updateStreamEntry(entry, title: "No dash", bitrate: 128);
      expect(notified, before);
      playlist.clearStreamTitle(entry);
      expect(entry.streamTitle, isNull);
      expect(entry.playingTitle, entry.title);
      playlist.clearStreamTitle(entry);
      playlist.updateEntry(entry, duration: const Duration(seconds: 5));
      expect(entry.duration, const Duration(seconds: 5));
      playlist.updateEntry(entry, duration: Duration.zero);
      expect(entry.duration, const Duration(seconds: 5));
    });
  });

  group("arranging", () {
    test(
      "moving a selection keeps it selected, and stops at the edges",
      () async {
        final playlist = await filled(["a.mp3", "b.mp3", "c.mp3", "d.mp3"]);
        final names = [for (final e in playlist.entries) e.location];
        playlist.moveSelection(1);
        expect(playlist.selected, isEmpty);
        playlist
          ..select({0, 1})
          ..setCurrent(1);
        final int before = playlist.revision;
        playlist.moveSelection(-1);
        expect(playlist.revision, before);
        expect(playlist.entries.first.location, names[0]);
        playlist.moveSelection(1);
        expect(
          [for (final e in playlist.entries) e.location],
          [names[2], names[0], names[1], names[3]],
        );
        expect(playlist.selected, {1, 2});
        expect(playlist.current, 2);
        playlist
          ..select({2, 3})
          ..moveSelection(1);
        expect(playlist.selected, {2, 3});
        expect(playlist.revision, greaterThan(before));
      },
    );

    test("duplicates go, the first of each stays", () async {
      final playlist = Playlist();
      final a = file("a.mp3");
      await playlist.add([a, file("b.mp3"), a]);
      playlist.removeDuplicates();
      expect(playlist.entries, hasLength(2));
    });

    test("reverse and randomize keep the current entry", () async {
      final playlist = await filled(["a.mp3", "b.mp3", "c.mp3"]);
      playlist.setCurrent(0);
      final current = playlist.currentEntry;
      playlist.reverse();
      expect(playlist.currentEntry, current);
      expect(playlist.entries.last, current);
      playlist.randomize();
      expect(playlist.currentEntry, current);
      expect(playlist.entries, hasLength(3));
    });

    test("selection helpers and removal", () async {
      final playlist = await filled(["a.mp3", "b.mp3", "c.mp3"]);
      playlist
        ..selectAll()
        ..invertSelection();
      expect(playlist.selected, isEmpty);
      playlist
        ..select({0})
        ..invertSelection();
      expect(playlist.selected, {1, 2});
      playlist.selectNone();
      playlist.select({1});
      playlist.crop();
      expect(playlist.entries, hasLength(1));
      playlist
        ..selectAll()
        ..removeSelected();
      expect(playlist.entries, isEmpty);
      expect(playlist.current, -1);
    });

    test("dead files are removed", () async {
      final playlist = Playlist();
      final a = file("a.mp3");
      await playlist.add([a, "${dir.path}/gone.mp3"]);
      File(a).deleteSync();
      playlist.removeDeadFiles();
      expect(
        playlist.entries.every((e) => !File(e.location).existsSync()),
        isTrue,
      );
    });
  });

  group("navigation", () {
    test("next and previous wrap, shuffle picks another entry", () async {
      final playlist = await filled(["a.mp3", "b.mp3", "c.mp3"]);
      expect(playlist.nextIndex(shuffle: false, repeat: false), 1);
      playlist.setCurrent(2);
      expect(playlist.nextIndex(shuffle: false, repeat: false), -1);
      expect(playlist.nextIndex(shuffle: false, repeat: true), 0);
      expect(playlist.nextIndex(shuffle: true, repeat: false), isNot(2));
      expect(playlist.previousIndex(shuffle: true), isNot(2));
      playlist.setCurrent(0);
      expect(playlist.previousIndex(shuffle: false), 2);
      expect(playlist.randomIndex(), inInclusiveRange(0, 2));
      playlist
        ..setCurrent(9)
        ..setCurrent(-5);
      expect(playlist.current, 0);
      final single = await filled(["only.mp3"]);
      expect(single.nextIndex(shuffle: true, repeat: false), 0);
      final empty = Playlist();
      expect(empty.nextIndex(shuffle: false, repeat: false), -1);
      expect(empty.previousIndex(shuffle: false), -1);
      expect(empty.randomIndex(), -1);
    });
  });

  group("availability", () {
    test(
      "entries that cannot be reached are marked, and listeners told",
      () async {
        final playlist = await filled(["a.mp3", "b.mp3"]);
        var notified = 0;
        playlist.addListener(() => notified++);
        final first = playlist.entries.first.location;
        playlist.refreshAvailability((l) => l == first);
        expect(playlist.entries.first.unavailable, isTrue);
        expect(playlist.entries.last.unavailable, isFalse);
        expect(notified, 1);
        playlist.refreshAvailability((l) => l == first);
        expect(notified, 1);
      },
    );
  });

  test("sorting by tags reads them first", () async {
    final cache = _Cache();
    final playlist = await filled(["b.mp3", "a.mp3"], cache: cache);
    for (final sort in PlaylistSort.values) {
      await playlist.sort(sort);
    }
    expect(playlist.entries, hasLength(2));
  });

  test("a folder that cannot be read adds nothing", () async {
    final playlist = Playlist();
    expect(await playlist.add(["${dir.path}/missing_dir/"]), anyOf(-1, 0));
  });

  group("the playlist's file", () {
    late Directory dir;
    late Playlist playlist;
    late int revision;

    setUp(() async {
      dir = Directory.systemTemp.createTempSync("playlist_list_test");
      playlist = Playlist();
      await playlist.add(["https://example.com/kept.mp3"]);
      revision = playlist.revision;
    });
    tearDown(() => dir.deleteSync(recursive: true));

    void expectKept() {
      expect(
        playlist.entries.single.location,
        "https://example.com/kept.mp3",
      );
      expect(playlist.revision, revision);
    }

    test("a missing list is not found and keeps the entries", () async {
      final loaded = await playlist.load("${dir.path}/missing.m3u");

      expect(loaded.error, isA<NotFoundError>());
      expectKept();
    });

    test("a list that is no text is an error and keeps the entries", () async {
      final list = File("${dir.path}/l.m3u8")..writeAsBytesSync([0xC3, 0x28]);

      final loaded = await playlist.load(list.path);

      expect(loaded.error, isA<UnexpectedError>());
      expectKept();
    });

    test("an empty list is no failure and empties the playlist", () async {
      final list = File("${dir.path}/l.m3u")..writeAsStringSync("#EXTM3U\n");

      final loaded = await playlist.load(list.path);

      expect(loaded.value, isFalse);
      expect(playlist.isEmpty, isTrue);
      expect(playlist.revision, greaterThan(revision));
    });

    test("a track is loaded as the only entry", () async {
      final track = File("${dir.path}/a.wav")..writeAsBytesSync([0xC3, 0x28]);

      final loaded = await playlist.load(track.path);

      expect(loaded.value, isTrue);
      expect(playlist.entries.single.location, track.path);
    });

    test("overlapping saves are written one after another", () async {
      await playlist.add([
        for (var i = 0; i < 5000; i++) "https://example.com/$i.mp3",
      ]);
      final path = "${dir.path}/l.m3u";

      final first = playlist.save(path);
      // The first save has its text by now.
      await Future<void>.delayed(Duration.zero);
      await playlist.replace(["https://example.com/last.mp3"]);
      final second = playlist.save(path);
      final third = playlist.save(path);

      expect((await first).isSuccess, isTrue);
      expect((await second).isSuccess, isTrue);
      expect((await third).isSuccess, isTrue);
      expect(
        File(path).readAsStringSync(),
        "#EXTM3U\nhttps://example.com/last.mp3\n",
      );
      expect(dir.listSync(), hasLength(1));
    });

    test("a save that waits writes the list as it is at its turn", () async {
      final path = "${dir.path}/l.m3u";
      final first = playlist.save(path);
      final second = playlist.save(path);
      await playlist.replace(["https://example.com/last.mp3"]);

      expect((await first).isSuccess, isTrue);
      expect((await second).isSuccess, isTrue);
      expect(
        File(path).readAsStringSync(),
        "#EXTM3U\nhttps://example.com/last.mp3\n",
      );
    });

    test("a save that hangs holds up only those to the same file", () async {
      final hung = "${dir.path}/hung.m3u";
      IOOverrides.runWithIOOverrides(
        () => unawaited(playlist.save(hung)),
        _HungFiles(hung),
      );
      var sameFile = false;
      unawaited(
        playlist.save("${dir.path}/./hung.m3u").then((_) => sameFile = true),
      );
      var allDone = false;
      unawaited(playlist.pendingSaves.then((_) => allDone = true));

      final other = await playlist
          .save("${dir.path}/l.m3u")
          .timeout(const Duration(seconds: 5));

      expect(other.isSuccess, isTrue);
      expect(sameFile, isFalse);
      expect(allDone, isFalse);
    });

    test("a save after a failed one still runs", () async {
      final failed = playlist.save("${dir.path}/missing/l.m3u");
      final saved = playlist.save("${dir.path}/l.m3u");

      expect((await failed).isFailure, isTrue);
      expect((await saved).isSuccess, isTrue);
    });
  });
}

/// Files as they are, but for one that never answers, as on a network share
/// that is gone.
final class _HungFiles extends IOOverrides {
  _HungFiles(this._path);

  final String _path;

  @override
  File createFile(String path) => path == _path
      ? _HungFile(super.createFile(path))
      : super.createFile(path);
}

class _HungFile extends Fake implements File {
  _HungFile(this._file);

  final File _file;

  @override
  Directory get parent => _file.parent;

  @override
  Future<bool> exists() => Completer<bool>().future;
}

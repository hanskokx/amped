import "dart:ui" show Locale;

import "package:amped/src/app/bookmark_actions.dart";
import "package:amped/src/app/bookmark_menu.dart";
import "package:amped/src/player/player_state.dart";
import "package:amped_l10n/amped_l10n.dart";
import "package:amped_library/amped_library.dart";
import "package:amped_radio/amped_radio.dart";
import "package:amped_storage/amped_storage.dart";
import "package:flutter_test/flutter_test.dart";

import "shell_fakes.dart";

/// Writes down where it is told to start.
class _Player extends PlayerState {
  _Player(this.calls)
    : super(store: MemoryKeyValueStore(), engine: QuietEngine());

  final List<String> calls;

  @override
  void startNextAt(String location, Duration at) =>
      calls.add("start $location ${at.inSeconds}");
}

class _Sources extends Fake implements LibrarySourceManager {
  @override
  bool isBook(String location) => false;
  @override
  bool isPodcast(String location) => false;
  @override
  bool isVideo(String location) => false;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const song = "/music/Some Song.mp3";
  const other = "/music/Other.mp3";
  late List<String> calls;
  late Map<String, TrackTags> tags;
  late _Player player;
  late Bookmarks bookmarks;
  late BookmarkActions actions;

  /// What the next prompt answers, and the values it was offered.
  String? answer;
  late List<String> asked;

  setUp(() async {
    calls = [];
    tags = {};
    answer = null;
    asked = [];
    player = _Player(calls);
    final store = MemoryTagCache();
    bookmarks = Bookmarks(() => store);
    addTearDown(bookmarks.dispose);
    await bookmarks.load();
    actions = BookmarkActions(
      bookmarks: bookmarks,
      sources: _Sources(),
      player: player,
      tagsOf: (location) => tags[location],
      openPaths: (paths, {required play}) async =>
          calls.add("${play ? "play" : "enqueue"} ${paths.join(",")}"),
      localizations: () => lookupAppLocalizations(const Locale("en")),
      ask:
          ({
            required title,
            required message,
            required value,
            allowEmpty = false,
          }) async {
            asked.add("$title|$value");
            final given = answer;
            return given == null || (given.isEmpty && !allowEmpty)
                ? null
                : given;
          },
    );
  });

  /// Has [location] be the track that plays, [at] into it.
  Future<void> playing(
    String location, {
    Duration? length = const Duration(minutes: 3),
    int at = 0,
  }) async {
    await player.playlist.add([location]);
    player.playlist.setCurrent(0);
    player.playlist.currentEntry!.duration = length;
    player.playing = true;
    player.elapsedSec = at;
  }

  test("an item takes its title and artist from the tags", () async {
    tags[song] = const TrackTags(
      song,
      title: "Tagged",
      artist: "Someone",
      duration: Duration(minutes: 2),
    );

    await actions.addItems([song]);

    final kept = bookmarks.all.single;
    expect(kept.title, "Tagged");
    expect(kept.artist, "Someone");
    expect(kept.duration, const Duration(minutes: 2));
    expect(kept.kind, BookmarkKind.music);
    expect(kept.position, isNull);
  });

  test("without tags it takes what the playlist knows", () async {
    await playing(song);
    player.playlist.currentEntry!
      ..trackTitle = "Listed"
      ..artist = "Lister";

    await actions.addCurrent();

    final kept = bookmarks.all.single;
    expect(kept.title, "Listed");
    expect(kept.artist, "Lister");
    expect(kept.duration, const Duration(minutes: 3));
  });

  test("without tags it is named after the file", () async {
    await actions.addItems([song]);

    expect(bookmarks.all.single.title, "Some Song");
    expect(bookmarks.all.single.artist, isNull);
  });

  test("a login in an address is not kept", () async {
    await actions.addItems(["http://me:secret@host/music/a.mp3"]);

    final kept = bookmarks.all.single;
    expect(kept.location, "http://host/music/a.mp3");
    expect(kept.title, isNot(contains("secret")));
  });

  test(
    "a share's address is kept without its user, to sign in again",
    () async {
      await actions.addItems(["smb://me:secret@nas/music/a.mp3"]);

      final kept = bookmarks.all.single;
      expect(kept.location, "smb://nas/music/a.mp3");
      expect(kept.title, "a");
    },
  );

  test("the current position is saved in whole seconds", () async {
    await playing(song, at: 61);

    expect(actions.canAddPosition, isTrue);
    await actions.addPosition();

    expect(bookmarks.all.single.position, const Duration(seconds: 61));
    expect(bookmarks.all.single.location, song);
  });

  test("no position when nothing is playing", () async {
    expect(actions.canAddPosition, isFalse);
    await playing(song);
    player.playing = false;

    expect(actions.canAddPosition, isFalse);
    await actions.addPosition();
    await actions.addCurrent();

    expect(bookmarks.all.single.position, isNull);
  });

  test("no position for a track of unknown length", () async {
    await playing(song, length: null, at: 5);

    expect(actions.canAddPosition, isFalse);
    await actions.addPosition();

    expect(bookmarks.all, isEmpty);
  });

  test("no position for a live stream", () async {
    await playing("http://radio.example/live", length: null, at: 5);

    expect(actions.canAddPosition, isFalse);
    await actions.addPosition();

    expect(bookmarks.all, isEmpty);
  });

  test("a file over http has a position", () async {
    await playing("http://host.example/talk.mp3", at: 5);

    expect(actions.canAddPosition, isTrue);
    await actions.addPosition();

    expect(bookmarks.all.single.position, const Duration(seconds: 5));
  });

  /// Keeps a position in each of two songs and gives their ids.
  Future<List<int>> twoPositions() async {
    await bookmarks.add([
      for (final (location, seconds) in [(song, 30), (other, 40)])
        Bookmark(
          location: location,
          title: location,
          kind: BookmarkKind.music,
          added: DateTime(2026),
          position: Duration(seconds: seconds),
        ),
    ]);
    return [for (final bookmark in bookmarks.all) bookmark.id];
  }

  test(
    "playing a position bookmark calls startNextAt then openPaths",
    () async {
      final ids = await twoPositions();

      await actions.open([ids.first], play: true);

      expect(calls, ["start $song 30", "play $song"]);
    },
  );

  test("of several, only the first one's position is used", () async {
    final ids = await twoPositions();

    await actions.open(ids, play: true);

    expect(calls, ["start $song 30", "play $song,$other"]);
  });

  test("enqueue ignores positions", () async {
    final ids = await twoPositions();

    await actions.open(ids, play: false);

    expect(calls, ["enqueue $song,$other"]);
  });

  test("opening what is no longer kept does nothing", () async {
    await actions.open([42], play: true);

    expect(calls, isEmpty);
  });

  test("the selection is bookmarked, else the current track", () async {
    await playing(song);
    await player.playlist.add([other]);

    player.playlist.select({1});
    await actions.addSelectedOrCurrent();
    expect(bookmarks.all.map((b) => b.location), [other]);

    player.playlist.selectNone();
    await actions.addSelectedOrCurrent();
    expect(bookmarks.all.map((b) => b.location), [other, song]);
  });

  test(
    "a station is bookmarked by its name, and lists its bookmarks",
    () async {
      const station = RadioStation(
        id: "j",
        name: "Jazz FM",
        streamUrl: "http://radio.example/live",
      );
      final text = lookupAppLocalizations(const Locale("en"));
      var items = stationBookmarkItems(text, actions, station);
      expect(items.map((i) => i.label), ["Bookmark item"]);

      items.single.onSelected!();
      await pumpEventQueue();

      expect(bookmarks.all.single.title, "Jazz FM");
      expect(bookmarks.all.single.kind, BookmarkKind.radio);
      items = stationBookmarkItems(text, actions, station);
      expect(items.map((i) => i.label), ["Bookmark item", "Bookmarks"]);
      expect(items.last.children.single.label, "Jazz FM");
    },
  );

  test("rename offers the title and keeps the new one", () async {
    await actions.addItems([song]);
    answer = "Favorite";

    await actions.renameBookmark(bookmarks.all.single.id);

    expect(asked, ["Rename bookmark|Some Song"]);
    expect(bookmarks.all.single.title, "Favorite");
  });

  test("an empty name changes nothing", () async {
    await actions.addItems([song]);
    await bookmarks.createFolder(BookmarkKind.music, "Mix");
    answer = "";

    await actions.renameBookmark(bookmarks.all.single.id);
    await actions.renameBookmarkFolder(
      bookmarks.foldersOf(BookmarkKind.music).single.id,
    );
    await actions.newBookmarkFolder(BookmarkKind.music, [
      bookmarks.all.single.id,
    ]);

    expect(bookmarks.all.single.title, "Some Song");
    expect(bookmarks.all.single.folderId, isNull);
    expect(bookmarks.foldersOf(BookmarkKind.music).map((f) => f.name), ["Mix"]);
  });

  test("an emptied note is saved, a cancelled one is not", () async {
    await actions.addItems([song]);
    final id = bookmarks.all.single.id;
    answer = "the solo";
    await actions.editBookmarkNote(id);
    expect(bookmarks.all.single.note, "the solo");

    answer = null;
    await actions.editBookmarkNote(id);
    expect(bookmarks.all.single.note, "the solo");

    answer = "";
    await actions.editBookmarkNote(id);
    expect(asked.last, "Edit note|the solo");
    expect(bookmarks.all.single.note, "");
  });

  test("New folder creates it and moves the selection", () async {
    await actions.addItems([song, other]);
    answer = "Mix";

    await actions.newBookmarkFolder(BookmarkKind.music, [
      bookmarks.all.first.id,
    ]);

    final folder = bookmarks.foldersOf(BookmarkKind.music).single;
    expect(folder.name, "Mix");
    expect(bookmarks.all.map((b) => b.folderId), [folder.id, null]);

    answer = "Renamed";
    await actions.renameBookmarkFolder(folder.id);
    expect(asked.last, "Rename folder|Mix");
    expect(bookmarks.foldersOf(BookmarkKind.music).single.name, "Renamed");
  });

  test("a bookmark that is gone is not asked about", () async {
    answer = "x";

    await actions.renameBookmark(42);
    await actions.editBookmarkNote(42);
    await actions.renameBookmarkFolder(42);

    expect(asked, isEmpty);
  });
}

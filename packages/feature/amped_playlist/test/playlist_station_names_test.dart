import "dart:io";

import "package:amped_media_source/amped_media_source.dart";
import "package:amped_playlist/amped_playlist.dart";
import "package:flutter_test/flutter_test.dart";

/// A [StationNames] over rows, recording the batches it was asked for. Its
/// answer takes a turn of the event loop, as the directory's call does, so
/// the tests see the queue drain in the background.
class _Names implements StationNames {
  _Names([Map<String, String>? rows]) : rows = rows ?? {};

  final Map<String, String> rows;
  final List<List<String>> batches = [];
  bool fail = false;

  @override
  Future<Map<String, String>> namesFor(Iterable<String> urls) async {
    batches.add(urls.toList());
    if (fail) throw StateError("broken directory");
    await Future<void>.delayed(Duration.zero);
    return {
      for (final url in urls)
        if (rows[url] case final name?) url: name,
    };
  }
}

void main() {
  group("station names", () {
    test("a stream takes the name of the station that plays it", () async {
      final names = _Names({"http://radio/stream": "Christmas Hits Radio"});
      final playlist = Playlist()..stationNames = names;
      var notified = 0;
      playlist.addListener(() => notified++);
      await playlist.add(["http://radio/stream"]);
      final before = notified;
      await pumpEventQueue();
      expect(playlist.entries.single.title, "Christmas Hits Radio");
      expect(notified, greaterThan(before));
    });

    test(
      "a title the list recorded is kept, the plain address is named",
      () async {
        final dir = Directory.systemTemp.createTempSync("station_names");
        addTearDown(() => dir.deleteSync(recursive: true));
        final list = File("${dir.path}/kept.m3u8")
          ..writeAsStringSync(
            "#EXTM3U\n"
            "#EXTINF:-1,Kept Name\n"
            "http://radio/kept\n"
            "#EXTINF:-1,http://radio/plain\n"
            "http://radio/plain\n",
          );
        final names = _Names({"http://radio/plain": "Plain Station"});
        final playlist = Playlist()..stationNames = names;
        await playlist.add([list.path]);
        await pumpEventQueue();
        expect(playlist.entries[0].title, "Kept Name");
        expect(playlist.entries[1].title, "Plain Station");
        expect(names.batches, [
          ["http://radio/plain"],
        ]);
      },
    );

    test("source tracks are not asked for", () async {
      final names = _Names();
      final playlist = Playlist()..stationNames = names;
      await playlist.add([SourceLocation.build("src", "1")]);
      await pumpEventQueue();
      expect(names.batches, isEmpty);
      expect(playlist.entries.single.title, SourceLocation.build("src", "1"));
    });

    test("the same address twice is asked once", () async {
      final names = _Names({"http://radio/stream": "Radio"});
      final playlist = Playlist()..stationNames = names;
      await playlist.add(["http://radio/stream", "http://radio/stream"]);
      await pumpEventQueue();
      expect(names.batches, [
        ["http://radio/stream"],
      ]);
      expect(playlist.entries.map((e) => e.title), ["Radio", "Radio"]);
    });

    test(
      "a failure puts the batch back for a later add to try again",
      () async {
        final names = _Names({"http://b/stream": "B"});
        names.fail = true;
        final playlist = Playlist()..stationNames = names;
        await playlist.add(["http://a/stream"]);
        await pumpEventQueue();
        expect(playlist.entries.single.title, "http://a/stream");
        expect(names.batches, [
          ["http://a/stream"],
        ]);
        names.fail = false;
        await playlist.add(["http://b/stream"]);
        await pumpEventQueue();
        expect(names.batches, [
          ["http://a/stream"],
          ["http://a/stream", "http://b/stream"],
        ]);
        expect(playlist.entries[0].title, "http://a/stream");
        expect(playlist.entries[1].title, "B");
      },
    );

    test("without station names the entries keep their addresses", () async {
      final playlist = Playlist();
      await playlist.add(["http://radio/stream"]);
      await pumpEventQueue();
      expect(playlist.entries.single.title, "http://radio/stream");
    });

    test(
      "a resolved name is saved, and kept when the list loads again",
      () async {
        final dir = Directory.systemTemp.createTempSync("station_save");
        addTearDown(() => dir.deleteSync(recursive: true));
        final names = _Names({"http://radio/stream": "Saved Station"});
        final playlist = Playlist()..stationNames = names;
        await playlist.add(["http://radio/stream"]);
        await pumpEventQueue();
        expect(playlist.entries.single.title, "Saved Station");

        final path = "${dir.path}/saved.m3u8";
        await playlist.save(path);
        expect(
          File(path).readAsStringSync(),
          contains("#EXTINF:-1,Saved Station\nhttp://radio/stream\n"),
        );

        // Loading the saved list keeps the name from the file; the directory
        // is not asked again.
        final asked = _Names();
        final reloaded = Playlist()..stationNames = asked;
        await reloaded.load(path, trustListTitles: false);
        expect(reloaded.entries.single.title, "Saved Station");
        expect(asked.batches, isEmpty);
      },
    );
  });
}

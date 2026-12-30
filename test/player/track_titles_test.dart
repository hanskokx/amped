import "package:amped/src/player/audio_engine.dart";
import "package:amped/src/player/track_titles.dart";
import "package:amped_playlist/amped_playlist.dart";
import "package:flutter/foundation.dart";
import "package:flutter_test/flutter_test.dart";

void main() {
  const String station = "http://radio.test/one";
  const String other = "http://radio.test/two";

  late Playlist playlist;
  late ValueNotifier<StreamInfo?> streamInfo;
  late TrackTitles titles;

  setUp(() async {
    playlist = Playlist();
    addTearDown(playlist.dispose);
    await playlist.add([station, other]);
    playlist
      ..entryAt(0).title = "One"
      ..entryAt(1).title = "Two"
      ..setCurrent(0);
    streamInfo = ValueNotifier(null);
    titles = TrackTitles(playlist: playlist, streamInfo: streamInfo);
  });

  test("a length reads m:ss under an hour, and h:mm:ss from there", () {
    expect(TrackTitles.length(const Duration(seconds: 168)), "2:48");
    expect(TrackTitles.length(const Duration(seconds: 3599)), "59:59");
    expect(TrackTitles.length(const Duration(hours: 1)), "1:00:00");
  });

  test("a track shows its number, its title and its length", () {
    expect(titles.title, "1. One");
    playlist
      ..setCurrent(1)
      ..updateEntry(
        playlist.entryAt(1),
        duration: const Duration(seconds: 65),
      );
    expect(titles.title, "2. Two (1:05)");
  });

  test("no track shows the program name, and its version once read", () {
    playlist.clear();
    expect(titles.title, "Amped");
    titles.version = "1.2.3";
    expect(titles.title, "Amped 1.2.3");
    expect(titles.idleTitle, "Amped 1.2.3");
  });

  group("a station", () {
    test("gives its entry the song title, until it stops", () {
      streamInfo.value = const StreamInfo(
        station,
        title: "Artist - Song",
        bitrate: 320,
        sampleRate: 44100,
      );
      final PlaylistEntry entry = playlist.entryAt(0);
      expect(titles.title, "1. Artist - Song");
      expect(entry.title, "One");
      expect((entry.bitrate, entry.sampleRate), (320, 44100));

      streamInfo.value = null;
      expect(titles.title, "1. One");
    });

    test("loses the song title when another one plays", () {
      streamInfo.value = const StreamInfo(station, title: "Song");
      playlist.setCurrent(1);
      streamInfo.value = const StreamInfo(other, title: "News");
      expect(playlist.entryAt(0).streamTitle, isNull);
      expect(titles.title, "2. News");
    });

    test("that is not the current entry gives nothing", () {
      streamInfo.value = const StreamInfo(other, title: "News");
      expect(titles.title, "1. One");
      expect(playlist.entryAt(1).streamTitle, isNull);
    });

    test("is not followed after dispose", () {
      titles.dispose();
      streamInfo.value = const StreamInfo(station, title: "Song");
      expect(titles.title, "1. One");
    });
  });
}

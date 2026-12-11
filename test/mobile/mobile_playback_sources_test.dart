import "dart:ui" show Locale;

import "package:amped/src/mobile/mobile_playback_sources.dart";
import "package:amped/src/player/audio_engine.dart";
import "package:amped/src/player/player_state.dart";
import "package:amped_l10n/amped_l10n.dart";
import "package:amped_library/amped_library.dart";
import "package:amped_playlist/amped_playlist.dart";
import "package:amped_storage/amped_storage.dart";
import "package:flutter_test/flutter_test.dart";
import "package:shared_preferences/shared_preferences.dart";

class _Sources implements LibrarySourceManager {
  final Set<String> books = {};
  final Set<String> podcasts = {};
  final Map<String, Duration> resume = {};

  @override
  bool isBook(String location) => books.contains(location);

  @override
  bool isPodcast(String location) => podcasts.contains(location);

  @override
  Future<Duration?> resumePosition(String location) async => resume[location];

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Ratings implements Ratings {
  final Map<String, int> stars = {};
  bool refuse = false;

  @override
  int ratingOf(String location) => stars[location] ?? 0;

  @override
  Future<void> rate(Iterable<String> locations, int value) async {
    if (refuse) return;
    for (final location in locations) {
      stars[location] = value;
    }
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Stats implements PlayStats {
  final List<(String, PlayKind)> played = [];

  @override
  Future<void> record(
    String location,
    PlayKind kind, {
    String? title,
    String? artist,
    String? album,
    DateTime? at,
  }) async => played.add((location, kind));

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final text = lookupAppLocalizations(const Locale("en"));
  late PlayerState player;
  late _Sources sources;
  late _Ratings ratings;
  late _Stats stats;
  late List<String> messages;
  late Set<String> deviceSongs;
  late MobilePlaybackSources playback;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    player = PlayerState(store: MemoryKeyValueStore(), engine: AudioEngine());
    sources = _Sources();
    ratings = _Ratings();
    stats = _Stats();
    messages = [];
    deviceSongs = {};
    playback = MobilePlaybackSources(
      player: player,
      sources: sources,
      ratings: ratings,
      playStats: stats,
      localizations: text,
      showMessage: messages.add,
      context: () => null,
      resolveLocation: (location) async => location,
      artworkOf: (_) async => null,
      isDeviceSong: deviceSongs.contains,
    );
  });

  test("stars are drawn as stars", () {
    expect(MobilePlaybackSources.starsOf(3), "★★★");
  });

  test("a rating a server took says nothing", () async {
    await playback.rate(["a"], 4);

    expect(ratings.ratingOf("a"), 4);
    expect(messages, isEmpty);
  });

  test("a rating a server did not take is said not to have worked", () async {
    ratings.refuse = true;

    await playback.rate(["a"], 4);

    expect(messages, [text.mobileRatingFailed]);
  });

  test("a song is counted as music, an episode as a podcast", () {
    sources.podcasts.add("episode");

    playback.countPlay(PlaylistEntry("song"));
    playback.countPlay(PlaylistEntry("episode"));

    expect(stats.played, [
      ("song", PlayKind.music),
      ("episode", PlayKind.podcast),
    ]);
  });

  test("an audiobook is not counted", () {
    sources.books.add("book");

    playback.countPlay(PlaylistEntry("book"));

    expect(stats.played, isEmpty);
  });

  test("a song of the Music library is offered no resume", () async {
    deviceSongs.add("song");
    sources.resume["song"] = const Duration(minutes: 5);

    expect(await playback.offerResume(PlaylistEntry("song")), isNull);
  });

  test("nothing saved, or only seconds, is not worth a question", () async {
    sources.resume["short"] = const Duration(seconds: 5);

    expect(await playback.offerResume(PlaylistEntry("none")), isNull);
    expect(await playback.offerResume(PlaylistEntry("short")), isNull);
  });

  test("with auto-resume on, the place it was left is taken", () async {
    player.autoResume = true;
    sources.resume["episode"] = const Duration(minutes: 5);

    expect(
      await playback.offerResume(PlaylistEntry("episode")),
      const Duration(minutes: 5),
    );
  });

  test("with nobody to ask, the music goes on where it was left", () async {
    sources.resume["episode"] = const Duration(minutes: 5);

    expect(
      await playback.offerResume(PlaylistEntry("episode")),
      const Duration(minutes: 5),
    );
  });
}

import "dart:async";

import "package:amped/src/mobile/mobile_playback_sources.dart";
import "package:amped/src/player/audio_engine.dart";
import "package:amped/src/player/player_assembly.dart";
import "package:amped/src/player/player_state.dart";
import "package:amped_downloads/amped_downloads.dart";
import "package:amped_l10n/amped_l10n.dart";
import "package:amped_library/amped_library.dart";
import "package:amped_media_source/amped_media_source.dart";
import "package:amped_playlist/amped_playlist.dart";
import "package:amped_storage/amped_storage.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";

/// An engine that plays everything, for a while.
class _PlayingEngine extends AudioEngine {
  @override
  Future<Duration?> play(
    String location, {
    required double volume,
    required double speed,
    required VoidCallback onFinished,
    Duration? crossfade,
  }) async => const Duration(minutes: 3);

  @override
  Future<void> stop() async {}
}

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

  final List<String> loaded = [];
  final List<(String, Duration, Duration, bool)> progress = [];

  @override
  Future<void> loadRating(String location) async => loaded.add(location);

  @override
  RemoteLoginPrompt? loginPrompt;

  @override
  Future<ShareSignIn> signInToShare(
    String location,
    Object error, {
    bool Function()? isWanted,
    void Function({required bool checking})? onChecking,
  }) async {
    try {
      final login = await loginPrompt!(
        const RemoteLoginRequest("smb://nas", source: "Living room"),
      );
      return login == null ? ShareSignIn.cancelled : ShareSignIn.signedIn;
    } on RemoteLoginPostponed {
      return ShareSignIn.later;
    }
  }

  @override
  DownloadService? downloads;

  @override
  Future<void> saveProgress(
    String location,
    Duration position,
    Duration length, {
    bool finished = false,
  }) async => progress.add((location, position, length, finished));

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

  Future<ShareSignIn> signIn({bool isWanted = true}) =>
      SourceLocation.shareSignIn!(
        "x",
        "refused",
        isWanted: () => isWanted,
        onChecking: ({required checking}) {},
      );

  final text = lookupAppLocalizations(const Locale("en"));
  late PlayerState player;
  late _Sources sources;
  late _Ratings ratings;
  late _Stats stats;
  late List<String> messages;
  late Set<String> deviceSongs;
  late List<String> postponed;
  late MobilePlaybackSources playback;

  setUp(() {
    player = PlayerAssembly.create(
      store: MemoryKeyValueStore(),
      engine: AudioEngine(),
    );
    sources = _Sources();
    ratings = _Ratings();
    stats = _Stats();
    messages = [];
    deviceSongs = {};
    postponed = [];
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
      postponeSignIn: postponed.add,
    );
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
    player.setAutoResume(true);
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

  test("the rating choices rate what they are for", () async {
    final items = playback.ratingItems(["a", "b"]);
    expect(items, isNotEmpty);
    final three = items.firstWhere((i) => i.label.trim() == "★★★");
    three.onSelected!();
    await pumpEventQueue();
    expect(ratings.ratingOf("a"), 3);
    expect(ratings.ratingOf("b"), 3);
  });

  test("ratings are loaded from the sources of what is asked for", () async {
    await playback.loadRatings(["a", "b"]);
    expect(sources.loaded, ["a", "b"]);
  });

  test("the playing item's rating is loaded once", () async {
    playback.loadPlayingRating();
    expect(sources.loaded, isEmpty);
    final playing = PlayerAssembly.create(
      store: MemoryKeyValueStore(),
      engine: _PlayingEngine(),
    );
    final other = MobilePlaybackSources(
      player: playing,
      sources: sources,
      ratings: ratings,
      playStats: stats,
      localizations: text,
      showMessage: messages.add,
      context: () => null,
      resolveLocation: (location) async => location,
      artworkOf: (_) async => null,
      isDeviceSong: deviceSongs.contains,
      postponeSignIn: postponed.add,
    );
    await playing.playlist.add(["/x/one.mp3"]);
    await playing.playIndex(0);
    other
      ..loadPlayingRating()
      ..loadPlayingRating();
    await pumpEventQueue();
    expect(sources.loaded, ["/x/one.mp3"]);
  });

  test("attached, the player plays what the sources hold", () async {
    final resolver = SourceLocation.resolver;
    final artwork = SourceLocation.artworkResolver;
    addTearDown(() {
      SourceLocation.resolver = resolver;
      SourceLocation.artworkResolver = artwork;
      SourceLocation.shareResolver = null;
      SourceLocation.shareSignIn = null;
    });
    playback.attach();
    // With no screen there is nobody to ask for a login.
    expect(
      await signIn(),
      ShareSignIn.unavailable,
    );
    expect(SourceLocation.shareResolver, isNotNull);
    expect(await SourceLocation.resolver!("x"), "x");
    expect(await SourceLocation.artworkResolver!("x"), isNull);
    expect(player.resumeOffer, isNotNull);
    expect(player.playCounter, isNotNull);
    player.progressReporter!(
      PlaylistEntry("episode"),
      const Duration(seconds: 30),
      const Duration(minutes: 10),
      finished: false,
    );
    deviceSongs.add("song");
    player.progressReporter!(
      PlaylistEntry("song"),
      const Duration(seconds: 30),
      const Duration(minutes: 10),
      finished: true,
    );
    await pumpEventQueue();
    expect(sources.progress.map((p) => p.$1), ["episode"]);
  });

  group("the offer to go on", () {
    BuildContext? context;

    setUp(() {
      context = null;
      playback = MobilePlaybackSources(
        player: player,
        sources: sources,
        ratings: ratings,
        playStats: stats,
        localizations: text,
        showMessage: messages.add,
        context: () => context,
        resolveLocation: (location) async => location,
        artworkOf: (_) async => null,
        isDeviceSong: deviceSongs.contains,
        postponeSignIn: postponed.add,
      );
      sources.resume["episode"] = const Duration(minutes: 5);
      player.setAutoResume(false);
    });

    Future<void> show(WidgetTester tester) async {
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Builder(
            builder: (c) {
              context = c;
              return const SizedBox();
            },
          ),
        ),
      );
    }

    testWidgets("is made, and Continue takes the place", (tester) async {
      await show(tester);
      Duration? answer;
      unawaited(
        playback
            .offerResume(PlaylistEntry("episode"))
            .then((value) => answer = value),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text(text.resumeContinue));
      await tester.pumpAndSettle();
      expect(answer, const Duration(minutes: 5));
    });

    testWidgets("a video follows the video setting", (tester) async {
      await show(tester);
      sources.resume["film.mp4"] = const Duration(minutes: 7);
      Duration? answer;
      unawaited(
        playback
            .offerResume(PlaylistEntry("film.mp4"))
            .then((value) => answer = value),
      );
      await tester.pumpAndSettle();
      expect(answer, const Duration(minutes: 7));
    });

    testWidgets("and Start over takes none", (tester) async {
      await show(tester);
      var answered = false;
      Duration? answer = const Duration(days: 1);
      unawaited(
        playback.offerResume(PlaylistEntry("episode")).then((value) {
          answered = true;
          answer = value;
        }),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text(text.resumeStartOver));
      await tester.pumpAndSettle();
      expect(answered, isTrue);
      expect(answer, isNull);
    });

    group("a share's login", () {
      const request = RemoteLoginRequest("smb://nas", source: "Living room");

      testWidgets("is asked for in a dialog", (tester) async {
        addTearDown(() {
          SourceLocation.resolver = null;
          SourceLocation.artworkResolver = null;
          SourceLocation.shareResolver = null;
          SourceLocation.shareSignIn = null;
        });
        await show(tester);
        playback.attach();
        ShareSignIn? result;
        unawaited(
          signIn().then((r) => result = r),
        );
        await tester.pumpAndSettle();
        expect(find.textContaining("Living room"), findsOneWidget);
        await tester.enterText(find.byType(TextField).first, "ann");
        await tester.tap(find.text(text.remoteLoginSignIn));
        await tester.pumpAndSettle();
        expect(result, ShareSignIn.signedIn);
        expect(find.byType(Dialog), findsNothing);
      });

      testWidgets("cancelled, is null", (tester) async {
        await show(tester);
        RemoteLogin? answer = const RemoteLogin("x", "");
        unawaited(playback.promptLogin(request).then((l) => answer = l));
        await tester.pumpAndSettle();
        await tester.tap(find.text(text.cancel));
        await tester.pumpAndSettle();
        expect(answer, isNull);
      });

      testWidgets("closed with the back button, is null", (tester) async {
        await show(tester);
        RemoteLogin? answer = const RemoteLogin("x", "");
        unawaited(playback.promptLogin(request).then((l) => answer = l));
        await tester.pumpAndSettle();
        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
        expect(answer, isNull);
        expect(find.byType(Dialog), findsNothing);
      });

      testWidgets("takes the place of one not wanted any more", (
        tester,
      ) async {
        await show(tester);
        var wanted = true;
        Object? outcome;
        unawaited(
          playback
              .promptLogin(
                RemoteLoginRequest("smb://old", isWanted: () => wanted),
              )
              .then<void>(
                (login) => outcome = "cancelled",
                onError: (Object error) => outcome = error,
              ),
        );
        await tester.pumpAndSettle();
        wanted = false;
        RemoteLogin? answer;
        unawaited(playback.promptLogin(request).then((l) => answer = l));
        await tester.pumpAndSettle();
        expect(outcome, isA<RemoteLoginNotAsked>());
        expect(find.byType(Dialog), findsOneWidget);
        await tester.enterText(find.byType(TextField).first, "ann");
        await tester.tap(find.text(text.remoteLoginSignIn));
        await tester.pumpAndSettle();
        expect(answer, const RemoteLogin("ann", ""));
        expect(find.byType(Dialog), findsNothing);
      });

      testWidgets("in the background is put off", (tester) async {
        addTearDown(() {
          SourceLocation.resolver = null;
          SourceLocation.artworkResolver = null;
          SourceLocation.shareResolver = null;
          SourceLocation.shareSignIn = null;
        });
        await show(tester);
        playback.attach();
        expect(playback.canAsk, isTrue);
        for (final state in [
          AppLifecycleState.inactive,
          AppLifecycleState.hidden,
          AppLifecycleState.paused,
        ]) {
          tester.binding.handleAppLifecycleStateChanged(state);
        }
        addTearDown(() {
          for (final state in [
            AppLifecycleState.hidden,
            AppLifecycleState.inactive,
            AppLifecycleState.resumed,
          ]) {
            tester.binding.handleAppLifecycleStateChanged(state);
          }
        });
        expect(playback.canAsk, isFalse);
        expect(await signIn(), ShareSignIn.later);
        expect(postponed, ["x"]);
        // One nobody wants any more is not put off.
        expect(await signIn(isWanted: false), ShareSignIn.later);
        expect(postponed, ["x"]);
        await expectLater(
          playback.promptLogin(
            RemoteLoginRequest("smb://nas", isWanted: () => false),
          ),
          throwsA(isA<RemoteLoginNotAsked>()),
        );
      });
    });
  });
}

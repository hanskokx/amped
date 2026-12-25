import "dart:async";

import "package:amped_l10n/amped_l10n.dart";
import "package:amped_media_source/amped_media_source.dart";
import "package:amped_video_cast/amped_video_cast.dart";
import "package:amped_video_cast/src/generated/video_cast_localizations.dart";
import "package:amped_video_cast/src/widgets/cast_button.dart";
import "package:dart_cast/dart_cast.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";

import "fake_cast.dart";

/// Holds the next connection back until completed.
Completer<void>? connectGate;

class _Session extends CastSession {
  _Session(super.device, {this.failLoad = false});

  bool failLoad;
  final List<String> calls = [];
  CastMedia? media;
  Completer<void>? loadGate;

  @override
  Future<void> connect() async {
    await connectGate?.future;
    await super.connect();
  }

  @override
  Future<void> loadMedia(CastMedia media) async {
    await loadGate?.future;
    if (failLoad) throw StateError("refused");
    this.media = media;
    calls.add("load");
  }

  @override
  Future<void> play() async => calls.add("play");

  @override
  Future<void> pause() async => calls.add("pause");

  @override
  Future<void> stop() async => calls.add("stop");

  @override
  Future<void> seek(Duration position) async =>
      calls.add("seek ${position.inSeconds}");

  @override
  Future<void> setVolume(double volume) async => calls.add("volume $volume");

  @override
  Future<void> setSubtitle(CastSubtitle? subtitle) async {}

  @override
  Future<void> disconnect() async => calls.add("disconnect");
}

void main() {
  late List<_Session> sessions;
  late List<String> events;
  late VideoCastController cast;
  var failLoad = false;

  VideoCastController build({bool pauseWhenLost = false}) =>
      VideoCastController(
        service: CastService(
          discoveryProviders: [
            FakeDiscovery([
              device("1", "Living room"),
              device("2", "Kitchen"),
            ]),
          ],
          sessionFactory: (device) {
            final session = _Session(device, failLoad: failLoad);
            sessions.add(session);
            return session;
          },
        ),
        pauseWhenLost: pauseWhenLost,
        onStarted: () => events.add("started"),
        onEnded: (at, paused) => events.add("ended ${at.inSeconds} $paused"),
        onFinished: () => events.add("finished"),
      );

  setUp(() {
    sessions = [];
    events = [];
    failLoad = false;
    connectGate = null;
    cast = build();
  });

  tearDown(() async {
    cast.dispose();
    await pumpEventQueue();
  });

  Future<void> start({
    String location = "https://example.com/a.mp4",
    Duration from = const Duration(seconds: 10),
    bool paused = false,
    String id = "1",
  }) async {
    cast.discover();
    await pumpEventQueue();
    await cast.cast(
      cast.targets.firstWhere((t) => t.id == id),
      location,
      title: "Title",
      from: from,
      volume: 1.5,
      paused: paused,
    );
  }

  test("a cast loads the media, sets the volume and starts", () async {
    await start();
    final session = sessions.single;
    expect(cast.active, isTrue);
    expect(cast.connecting, isFalse);
    expect(cast.current!.name, "Living room");
    expect(cast.position, const Duration(seconds: 10));
    expect(session.media!.url, "https://example.com/a.mp4");
    expect(session.calls, ["load", "volume 1.0"]);
    expect(events, ["started"]);
  });

  test("pause, seek, volume and the position follow the device", () async {
    await start(paused: true);
    expect(cast.paused, isTrue);
    expect(sessions.single.calls, contains("pause"));
    cast.setPaused(false);
    cast.seek(const Duration(seconds: 30));
    cast.setVolume(0.25);
    cast.setVolume(-1);
    await pumpEventQueue();
    expect(cast.paused, isFalse);
    expect(cast.position, const Duration(seconds: 30));
    expect(
      sessions.single.calls,
      containsAll(["play", "seek 30", "volume 0.25", "volume 0.0"]),
    );
    sessions.single.updatePosition(const Duration(seconds: 45));
    await pumpEventQueue();
    expect(cast.position, const Duration(seconds: 45));
  });

  test("stopping ends the session and says where it got to", () async {
    await start();
    sessions.single.updatePosition(const Duration(seconds: 20));
    await pumpEventQueue();
    await cast.stop();
    expect(cast.active, isFalse);
    expect(cast.current, isNull);
    expect(sessions.single.calls, containsAll(["stop", "disconnect"]));
    expect(events.last, "ended 20 false");
    await cast.stop();
    expect(events.where((e) => e.startsWith("ended")), hasLength(1));
  });

  test("while held, the last track no longer says where it is", () async {
    await start();
    cast.hold();
    // Where the next track is to start.
    cast.seek(const Duration(seconds: 30));
    sessions.single.updatePosition(const Duration(seconds: 12));
    await pumpEventQueue();
    expect(cast.position, const Duration(seconds: 30));
    expect(sessions.single.calls, isNot(contains("seek 30")));
  });

  test("a silent stop tells nobody", () async {
    await start();
    await cast.stop(silent: true);
    expect(events, ["started"]);
  });

  test("the next track keeps the connection, and may be held for", () async {
    await start();
    cast.hold();
    expect(cast.holding, isTrue);
    expect(cast.position, Duration.zero);
    await cast.cast(
      cast.targets.first,
      "https://example.com/b.mp4",
      title: "B",
      from: Duration.zero,
      volume: 1,
      paused: false,
    );
    expect(sessions, hasLength(1));
    expect(cast.holding, isFalse);
    expect(sessions.single.media!.url, "https://example.com/b.mp4");
    cast.hold();
    sessions.single.stateMachine.forceState(SessionState.idle);
    await pumpEventQueue();
    expect(events.contains("finished"), isFalse);
  });

  test("a cast to another device ends the first", () async {
    await start();
    await cast.cast(
      cast.targets.last,
      "https://example.com/b.mp4",
      title: "B",
      from: Duration.zero,
      volume: 1,
      paused: false,
    );
    expect(sessions, hasLength(2));
    expect(sessions.first.calls, contains("disconnect"));
    expect(cast.current!.name, "Kitchen");
  });

  test("a device that reaches the end moves the player on", () async {
    await start();
    final session = sessions.single
      ..updateDuration(const Duration(seconds: 60));
    session.stateMachine.forceState(SessionState.playing);
    session.updatePosition(const Duration(seconds: 58));
    await pumpEventQueue();
    session.stateMachine.forceState(SessionState.idle);
    await pumpEventQueue();
    expect(events, contains("finished"));
    expect(cast.active, isTrue);
  });

  test("pausing and playing on the device shows here", () async {
    await start();
    final session = sessions.single;
    session.stateMachine.forceState(SessionState.paused);
    await pumpEventQueue();
    expect(cast.paused, isTrue);
    session.stateMachine.forceState(SessionState.playing);
    await pumpEventQueue();
    expect(cast.paused, isFalse);
    session.stateMachine.forceState(SessionState.buffering);
    await pumpEventQueue();
  });

  test("a device that drops the video before it played is a failure", () async {
    await start();
    sessions.single.stateMachine.forceState(SessionState.idle);
    await pumpEventQueue();
    expect(cast.active, isFalse);
    expect(cast.failure, CastFailure.failed);
    expect(events.last, startsWith("ended"));
  });

  test("a device that went away ends the cast", () async {
    await start();
    sessions.single.stateMachine.forceState(SessionState.disconnected);
    await pumpEventQueue();
    expect(cast.active, isFalse);
    expect(events.last, startsWith("ended"));
  });

  for (final lost in [SessionState.disconnected, SessionState.idle]) {
    test("a cast lost as ${lost.name} comes back paused where asked", () async {
      cast = build(pauseWhenLost: true);
      await start();
      sessions.single.updatePosition(const Duration(seconds: 20));
      await pumpEventQueue();
      sessions.single.stateMachine.forceState(lost);
      await pumpEventQueue();
      expect(events.last, "ended 20 true");
    });
  }

  test("a stop asked for keeps playing", () async {
    cast = build(pauseWhenLost: true);
    await start();
    await cast.stop();
    expect(events.last, "ended 10 false");
  });

  test("a dropped cast comes back paused", () async {
    cast = build(pauseWhenLost: true);
    await start();
    await cast.drop();
    expect(events.last, "ended 10 true");
  });

  test("without pauseWhenLost a disconnect keeps playing", () async {
    await start();
    sessions.single.stateMachine.forceState(SessionState.disconnected);
    await pumpEventQueue();
    expect(events.last, "ended 10 false");
  });

  test("a following track that fails comes back paused", () async {
    cast = build(pauseWhenLost: true);
    await start();
    sessions.single.failLoad = true;
    await cast.cast(
      cast.targets.first,
      "https://example.com/b.mp4",
      title: "B",
      from: const Duration(seconds: 3),
      volume: 1,
      paused: false,
    );
    expect(events.last, "ended 3 true");
  });

  Future<void> castNow(String location) => cast.cast(
    cast.targets.first,
    location,
    title: "T",
    from: Duration.zero,
    volume: 1,
    paused: false,
  );

  Future<void> found() async {
    cast.discover();
    await pumpEventQueue();
  }

  test("stopping while connecting leaves the device alone", () async {
    await found();
    connectGate = Completer();
    final casting = castNow("https://example.com/a.mp4");
    await pumpEventQueue();

    await cast.stop();
    connectGate!.complete();
    await casting;

    expect(cast.active, isFalse);
    expect(cast.connecting, isFalse);
    expect(sessions.single.media, isNull);
    expect(events, isEmpty);
  });

  test("pausing while connecting starts the device paused", () async {
    await found();
    connectGate = Completer();
    final casting = castNow("https://example.com/a.mp4");
    await pumpEventQueue();

    cast.setPaused(true);
    connectGate!.complete();
    await casting;

    expect(cast.paused, isTrue);
    expect(sessions.single.calls, contains("pause"));
  });

  test("a stopped following track that then fails changes nothing", () async {
    await start();
    final session = sessions.single..loadGate = Completer();
    final following = castNow("https://example.com/b.mp4");
    await pumpEventQueue();

    await cast.stop();
    session.failLoad = true;
    session.loadGate!.complete();
    await following;

    expect(events, ["started", "ended 0 false"]);
    expect(cast.failure, isNull);
  });

  test("skipping while connecting casts only the new track", () async {
    await found();
    connectGate = Completer();
    final first = castNow("https://example.com/a.mp4");
    await pumpEventQueue();

    cast.hold();
    final gate = connectGate!;
    connectGate = null;
    final second = castNow("https://example.com/b.mp4");
    await second;
    gate.complete();
    await first;

    expect(sessions.first.media, isNull);
    expect(sessions.last.media!.url, "https://example.com/b.mp4");
    expect(cast.active, isTrue);
    expect(events, ["started"]);
  });

  test("a track skipped to while connecting that fails comes back", () async {
    cast = build(pauseWhenLost: true);
    await found();
    connectGate = Completer();
    final first = castNow("https://example.com/a.mp4");
    await pumpEventQueue();

    cast.hold();
    final gate = connectGate!;
    connectGate = null;
    failLoad = true;
    await castNow("https://example.com/b.mp4");
    gate.complete();
    await first;

    expect(events, ["ended 0 true"]);
  });

  test("a following track the device cannot play ends the cast", () async {
    cast = build(pauseWhenLost: true);
    await start();

    cast.hold();
    await castNow("/music/a.ape");
    await pumpEventQueue();

    expect(cast.active, isFalse);
    expect(cast.failure, CastFailure.unsupported);
    expect(events.last, "ended 0 true");
  });

  test("an audiobook file goes to a device as sound", () async {
    expect(VideoCastController.mediaType("/books/a.m4b"), CastMediaType.mp4);
    expect(await VideoCastController.audioType("/books/a.m4b"), "audio/mp4");
  });

  test("a device that refuses the media is a failure", () async {
    failLoad = true;
    await start();
    expect(cast.active, isFalse);
    expect(cast.failure, CastFailure.failed);
    expect(cast.connecting, isFalse);
    // Starting again clears it.
    failLoad = false;
    await start();
    expect(cast.failure, isNull);
    expect(cast.active, isTrue);
  });

  test(
    "a track that was to follow plays here when the device refuses",
    () async {
      await start();
      sessions.single.failLoad = true;
      await cast.cast(
        cast.targets.first,
        "https://example.com/b.mp4",
        title: "B",
        from: const Duration(seconds: 3),
        volume: 1,
        paused: false,
      );
      expect(cast.failure, CastFailure.failed);
      expect(cast.active, isFalse);
      expect(events.last, "ended 3 false");
    },
  );

  test("a format a device can't play is unsupported", () async {
    await start();
    await cast.cast(
      cast.targets.first,
      "/files/video.mkv",
      title: "B",
      from: Duration.zero,
      volume: 1,
      paused: false,
    );
    expect(cast.failure, CastFailure.unsupported);
    expect(cast.active, isTrue);
  });

  test("an FCast device takes a Matroska file a Chromecast cannot", () async {
    final fcast = VideoCastController(
      service: CastService(
        discoveryProviders: [
          FakeDiscovery([device("f", "Phone", protocol: CastProtocol.fcast)]),
        ],
        sessionFactory: (device) {
          final session = _Session(device);
          sessions.add(session);
          return session;
        },
      ),
    );
    addTearDown(fcast.dispose);
    fcast.discover();
    await pumpEventQueue();
    await fcast.cast(
      fcast.targets.single,
      "/files/video.mkv",
      title: "B",
      from: Duration.zero,
      volume: 1,
      paused: false,
    );
    expect(fcast.failure, isNull);
    expect(fcast.active, isTrue);
    expect(sessions.single.media!.type, CastMediaType.mkv);
  });

  test(
    "an unknown device or format is unsupported, and failed() says so",
    () async {
      cast.failed();
      expect(cast.failure, CastFailure.failed);
      await cast.cast(
        const CastTarget(id: "nope", name: "Nope"),
        "https://example.com/a.mp4",
        title: "t",
        from: Duration.zero,
        volume: 1,
        paused: false,
      );
      expect(cast.failure, CastFailure.unsupported);
    },
  );

  test("a local file goes as a file", () async {
    await start(location: "/videos/a.mp4");
    expect(sessions.single.media!.isLocalFile, isTrue);
    expect(sessions.single.media!.url, "/videos/a.mp4");
  });

  test("a media server's tracks can be cast whatever their name", () {
    expect(
      VideoCastController.canCast(SourceLocation.build("plex-1", "item.mkv")),
      isTrue,
    );
    // A local Matroska file goes to an FCast receiver, which plays it; a
    // format no device plays goes nowhere.
    expect(VideoCastController.canCast("/v/a.mkv"), isTrue);
    expect(VideoCastController.canCast("/v/a.avi"), isFalse);
  });

  test("a network share's items cannot be cast", () {
    SourceLocation.shareCheck = (location) => location.contains("nas");
    addTearDown(() => SourceLocation.shareCheck = null);
    expect(
      VideoCastController.canCast(SourceLocation.build("nas", "a.mp4")),
      isFalse,
    );
    expect(
      VideoCastController.canCast(SourceLocation.build("plex-1", "a.mp4")),
      isTrue,
    );
  });

  group("the Cast button and menu", () {
    final l = lookupVideoCastLocalizations(const Locale("en"));
    final app = lookupAppLocalizations(const Locale("en"));

    testWidgets("opens the device list, casts, and stops", (tester) async {
      final picked = <String>[];
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: VideoCastLocalizations.localizationsDelegates,
          home: Scaffold(
            body: Center(
              child: CastButton(
                cast: cast,
                onCast: (target) async {
                  picked.add(target.name);
                  await cast.cast(
                    target,
                    "https://example.com/a.mp4",
                    title: "T",
                    from: Duration.zero,
                    volume: 1,
                    paused: false,
                  );
                },
                onActivity: () => picked.add("activity"),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.byIcon(Icons.cast));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      expect(find.text("Living room"), findsOneWidget);
      expect(find.text("Kitchen"), findsOneWidget);
      await tester.pump(const Duration(seconds: 7));
      expect(find.text(l.videoCastSearchAgain), findsOneWidget);
      await tester.tap(find.text(l.videoCastSearchAgain));
      await tester.pump();
      await tester.pump(const Duration(seconds: 7));
      await tester.tap(find.text("Kitchen"));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      expect(picked, containsAll(["Kitchen", "activity"]));
      expect(find.byIcon(Icons.cast_connected), findsOneWidget);

      await tester.tap(find.byIcon(Icons.cast_connected));
      await tester.pump();
      expect(find.text(l.videoCastingTo("Kitchen")), findsOneWidget);
      await tester.tap(find.text(l.videoCastStop));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      expect(cast.active, isFalse);
      await tester.pump(const Duration(seconds: 7));
    });

    testWidgets("the list explains a failure and an empty search", (
      tester,
    ) async {
      Widget list({
        List<CastTarget> targets = const [],
        bool searching = false,
        CastFailure? failure,
      }) => MaterialApp(
        localizationsDelegates: VideoCastLocalizations.localizationsDelegates,
        home: Scaffold(
          body: CastDeviceList(
            targets: targets,
            searching: searching,
            casting: null,
            failure: failure,
            onSelected: (_) {},
            onStop: () {},
            onSearch: () {},
          ),
        ),
      );
      await tester.pumpWidget(list(searching: true));
      expect(find.text(l.videoCastSearching), findsOneWidget);
      await tester.pumpWidget(list(failure: CastFailure.unsupported));
      expect(find.text(l.videoCastUnsupported), findsOneWidget);
      expect(find.text(l.videoCastNone), findsOneWidget);
      await tester.pumpWidget(list(failure: CastFailure.failed));
      expect(find.text(l.videoCastFailed), findsOneWidget);
    });

    test("the menu lists devices, then the way back while casting", () async {
      cast.discover();
      await pumpEventQueue();
      final idle = CastMenu.item(
        localizations: app,
        device: cast,
        canStart: true,
        onCast: (_) async {},
      );
      expect(idle.children.map((c) => c.label), contains("Kitchen"));
      await start();
      final casting = CastMenu.item(
        localizations: app,
        device: cast,
        canStart: false,
        onCast: (_) async {},
      );
      expect(casting.enabled, isTrue);
      expect(
        casting.children.map((c) => c.label),
        contains(l.videoCastStop),
      );
    });
  });
}

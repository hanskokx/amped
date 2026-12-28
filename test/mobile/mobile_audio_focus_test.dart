import "dart:async";

import "package:amped/src/mobile/mobile_audio_focus.dart";
import "package:amped/src/player/player_state.dart";
import "package:audio_session/audio_session.dart";
import "package:flutter/widgets.dart";
import "package:flutter_test/flutter_test.dart";

/// Only whether it plays, and the two buttons the focus presses.
class _Player extends ChangeNotifier implements PlayerState {
  @override
  bool playing = false;
  @override
  bool paused = false;
  @override
  bool casting = false;

  @override
  void pause() {
    paused = !paused;
    playing = !paused;
    notifyListeners();
  }

  @override
  void togglePlay() {
    paused = false;
    playing = true;
    notifyListeners();
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Session extends Fake implements AudioSession {
  final List<AudioSessionConfiguration> configured = [];
  final StreamController<AudioInterruptionEvent> interruptions =
      StreamController.broadcast(sync: true);
  final StreamController<void> noisy = StreamController.broadcast(sync: true);
  bool grants = true;
  bool fails = false;
  int activated = 0;

  Future<void> close() async {
    await interruptions.close();
    await noisy.close();
  }

  @override
  Future<void> configure(AudioSessionConfiguration configuration) async =>
      configured.add(configuration);

  @override
  Stream<AudioInterruptionEvent> get interruptionEventStream =>
      interruptions.stream;

  @override
  Stream<void> get becomingNoisyEventStream => noisy.stream;

  @override
  Future<bool> setActive(
    bool active, {
    AVAudioSessionSetActiveOptions? avAudioSessionSetActiveOptions,
    AndroidAudioFocusGainType? androidAudioFocusGainType,
    AndroidAudioAttributes? androidAudioAttributes,
    bool? androidWillPauseWhenDucked,
    AudioSessionConfiguration fallbackConfiguration =
        const AudioSessionConfiguration.music(),
  }) async {
    activated++;
    if (fails) throw Exception("no session");
    return grants;
  }
}

void main() {
  final binding = TestWidgetsFlutterBinding.ensureInitialized();
  late _Player player;
  late MobileAudioFocus focus;

  setUp(() {
    player = _Player()..playing = true;
    focus = MobileAudioFocus(player, _Session());
  });

  void interrupt(bool begin, AudioInterruptionType type) =>
      focus.interrupted(AudioInterruptionEvent(begin, type));

  test("a call, another sound or unplugging leaves a cast playing", () {
    player.casting = true;
    interrupt(true, AudioInterruptionType.pause);
    interrupt(false, AudioInterruptionType.pause);
    interrupt(true, AudioInterruptionType.unknown);
    focus.unplugged();
    expect(player.playing, isTrue);
  });

  test("a call that ends during a cast is forgotten", () {
    interrupt(true, AudioInterruptionType.pause);
    player.casting = true;
    interrupt(false, AudioInterruptionType.pause);
    player.casting = false;

    interrupt(false, AudioInterruptionType.pause);

    expect(player.paused, isTrue);
  });

  test("a refused audio session does not pause a cast", () async {
    final session = _Session()..grants = false;
    player
      ..playing = false
      ..casting = true;
    final focus = MobileAudioFocus(player, session);
    addTearDown(focus.dispose);
    await focus.start();

    player.togglePlay();
    await pumpEventQueue();

    expect(session.activated, 1);
    expect(player.playing, isTrue);
  });

  test("a call pauses the music, which goes on after it", () {
    interrupt(true, AudioInterruptionType.pause);
    expect(player.paused, isTrue);
    interrupt(false, AudioInterruptionType.pause);
    expect(player.playing, isTrue);
  });

  test("iOS signals the resume on the end, not the start", () {
    // iOS reports an interruption's begin as unknown and names the type only
    // on the end, so a resume decided at the start never happens.
    interrupt(true, AudioInterruptionType.unknown);
    expect(player.paused, isTrue);
    interrupt(false, AudioInterruptionType.pause);
    expect(player.playing, isTrue);
  });

  test("music that was paused stays paused after a call", () {
    player.pause();
    interrupt(true, AudioInterruptionType.pause);
    interrupt(false, AudioInterruptionType.pause);
    expect(player.paused, isTrue);
  });

  test("another player taking over for good pauses without resuming", () {
    interrupt(true, AudioInterruptionType.unknown);
    interrupt(false, AudioInterruptionType.unknown);
    expect(player.paused, isTrue);
  });

  test("a passing sound leaves the music alone", () {
    interrupt(true, AudioInterruptionType.duck);
    expect(player.playing, isTrue);
  });

  test("pulling out headphones pauses", () {
    focus.unplugged();
    expect(player.paused, isTrue);
  });

  group("started", () {
    late _Session session;

    setUp(() async {
      session = _Session();
      player = _Player();
      focus = MobileAudioFocus(player, session);
      await focus.start();
    });

    tearDown(() async {
      await focus.dispose();
      await session.close();
    });

    test("it is set up for music", () {
      expect(session.configured, hasLength(1));
    });

    test("the audio is taken when the music starts", () async {
      player
        ..playing = true
        ..notifyListeners();
      await pumpEventQueue();
      expect(session.activated, 1);
      expect(player.playing, isTrue);
      // A change that is not a start takes nothing again.
      player.notifyListeners();
      await pumpEventQueue();
      expect(session.activated, 1);
    });

    test("music that is refused the audio is paused", () async {
      session.grants = false;
      player
        ..playing = true
        ..notifyListeners();
      await pumpEventQueue();
      expect(player.paused, isTrue);
    });

    test("a session that fails leaves the music be", () async {
      session.fails = true;
      player
        ..playing = true
        ..notifyListeners();
      await pumpEventQueue();
      expect(player.playing, isTrue);
    });

    test("the audio is set up again each time the music starts", () async {
      // Another plugin may have changed the session since, so that it mixes
      // with other apps, which leaves no controls on the lock screen.
      player
        ..playing = true
        ..notifyListeners();
      await pumpEventQueue();
      expect(session.configured, hasLength(2));
    });

    group("coming back to the app", () {
      late bool otherAudio;

      setUp(() async {
        await focus.dispose();
        session = _Session();
        otherAudio = false;
        focus = MobileAudioFocus(
          player,
          session,
          otherAudioPlaying: () async => otherAudio,
        );
        await focus.start();
      });

      Future<int> resumeAndCount() async {
        final before = session.configured.length;
        binding
          ..handleAppLifecycleStateChanged(AppLifecycleState.inactive)
          ..handleAppLifecycleStateChanged(AppLifecycleState.resumed);
        await pumpEventQueue();
        return session.configured.length - before;
      }

      test("sets the audio up again while music plays", () async {
        player.playing = true;
        expect(await resumeAndCount(), 1);
      });

      test("sets it up again for paused music", () async {
        player.paused = true;
        expect(await resumeAndCount(), 1);
      });

      test("leaves another app's sound alone when paused", () async {
        player.paused = true;
        otherAudio = true;
        expect(await resumeAndCount(), 0);
      });

      test("leaves the audio alone with nothing to play", () async {
        expect(await resumeAndCount(), 0);
      });
    });

    test("the system's events reach it", () async {
      player
        ..playing = true
        ..notifyListeners();
      await pumpEventQueue();
      session.interruptions.add(
        AudioInterruptionEvent(true, AudioInterruptionType.pause),
      );
      expect(player.paused, isTrue);
      session.interruptions.add(
        AudioInterruptionEvent(false, AudioInterruptionType.pause),
      );
      expect(player.playing, isTrue);
      session.noisy.add(null);
      expect(player.paused, isTrue);
    });
  });
}

import "package:amped/src/mobile/mobile_audio_focus.dart";
import "package:amped/src/player/player_state.dart";
import "package:audio_session/audio_session.dart";
import "package:flutter/foundation.dart";
import "package:flutter_test/flutter_test.dart";

/// Only whether it plays, and the two buttons the focus presses.
class _Player extends ChangeNotifier implements PlayerState {
  @override
  bool playing = false;
  @override
  bool paused = false;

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

class _Session extends Fake implements AudioSession {}

void main() {
  late _Player player;
  late MobileAudioFocus focus;

  setUp(() {
    player = _Player()..playing = true;
    focus = MobileAudioFocus(player, _Session());
  });

  void interrupt(bool begin, AudioInterruptionType type) =>
      focus.interrupted(AudioInterruptionEvent(begin, type));

  test("a call pauses the music, which goes on after it", () {
    interrupt(true, AudioInterruptionType.pause);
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
}

import "package:amped/src/player/loading_notice.dart";
import "package:amped/src/player/playback_outputs.dart";
import "package:amped_library/amped_library.dart";
import "package:flutter/foundation.dart";
import "package:flutter_test/flutter_test.dart";

import "quiet_outputs.dart";

/// An engine that says it crosses over into the next track when told to.
class _FadingAudio extends QuietAudio {
  @override
  bool crossfading = false;
}

void main() {
  late _FadingAudio audio;
  late PlaybackOutputs outputs;
  late ValueNotifier<RemoteProgress?> buffering;
  late ValueNotifier<bool> checkingLogin;
  late LoadingNotice notice;

  setUp(() {
    audio = _FadingAudio();
    outputs = PlaybackOutputs(audio: audio, video: null);
    buffering = ValueNotifier(null);
    checkingLogin = ValueNotifier(false);
    notice = LoadingNotice(
      outputs: outputs,
      buffering: buffering,
      checkingLogin: checkingLogin,
    );
  });

  test("shows while the engine loads a track", () {
    expect(notice.isLoading.value, isFalse);
    audio.loading.value = true;
    expect(notice.isLoading.value, isTrue);
    audio.loading.value = false;
    expect(notice.isLoading.value, isFalse);
  });

  test("shows while a login is tried", () {
    checkingLogin.value = true;
    expect(notice.isLoading.value, isTrue);
    checkingLogin.value = false;
    expect(notice.isLoading.value, isFalse);
  });

  test("does not show while casting", () {
    outputs.cast = QuietDevice();
    audio.loading.value = true;
    expect(notice.isLoading.value, isFalse);
  });

  test("does not show while one track crosses over into the next", () {
    audio
      ..crossfading = true
      ..loading.value = true;
    expect(notice.isLoading.value, isFalse);
  });

  test("gives way to the progress of a copy", () {
    checkingLogin.value = true;
    buffering.value = const RemoteProgress(1, 2, Duration.zero);
    expect(notice.isLoading.value, isFalse);
    audio.loading.value = true;
    expect(notice.isLoading.value, isFalse);
  });

  test("follows nothing after dispose", () {
    notice.dispose();
    audio.loading.value = true;
    checkingLogin.value = true;
    buffering.value = const RemoteProgress(1, 2, Duration.zero);
    expect(notice.isLoading.value, isFalse);
  });
}

import "package:amped/src/player/playback_outputs.dart";
import "package:flutter/foundation.dart";
import "package:flutter_test/flutter_test.dart";

import "quiet_outputs.dart";

void main() {
  late QuietAudio audio;
  late QuietVideo video;
  late QuietDevice device;
  late PlaybackOutputs outputs;
  late int notified;
  late int castChanged;

  setUp(() {
    audio = QuietAudio()..position = const Duration(seconds: 1);
    video = QuietVideo()..position = const Duration(seconds: 2);
    device = QuietDevice()..position = const Duration(seconds: 3);
    notified = 0;
    castChanged = 0;
    outputs = PlaybackOutputs(audio: audio, video: video)
      ..addListener(() => notified++)
      ..castChanges.addListener(() => castChanged++);
  });

  group("the position", () {
    test("is the audio engine's when nothing else plays", () {
      expect(outputs.onVideo, isFalse);
      expect(outputs.position, const Duration(seconds: 1));
    });

    test("is the video's while one plays", () {
      video.active = true;
      expect(outputs.onVideo, isTrue);
      expect(outputs.position, const Duration(seconds: 2));
    });

    test("is the device's while casting, a video too", () {
      video.active = true;
      outputs.cast = device;
      expect(outputs.position, const Duration(seconds: 3));

      device.active = false;
      expect(outputs.position, const Duration(seconds: 2));
    });

    test("is the audio engine's with no video engine", () {
      final PlaybackOutputs alone = PlaybackOutputs(audio: audio, video: null);
      addTearDown(alone.dispose);
      expect(alone.onVideo, isFalse);
      expect(alone.position, const Duration(seconds: 1));
    });
  });

  group("the device", () {
    test("is cast to while it plays or is being changed", () {
      expect(outputs.casting, isFalse);
      outputs.cast = device;
      expect(outputs.casting, isTrue);
      device.active = false;
      expect(outputs.casting, isFalse);
      device.connecting = true;
      expect(outputs.casting, isFalse);
      device.switching = true;
      expect(outputs.casting, isTrue);
    });

    test("tells of its changes, but not as the outputs' own", () {
      outputs.cast = device;
      expect(castChanged, 1);
      device.report();
      expect(castChanged, 2);
      outputs.cast = null;
      expect(castChanged, 3);
      device.report();
      expect(castChanged, 3);
      expect(device.isFollowed, isFalse);
      expect(notified, 0);
    });

    test("is no longer followed once the outputs are disposed", () {
      outputs
        ..cast = device
        ..dispose();
      device.report();
      expect(castChanged, 1);
      expect(device.isFollowed, isFalse);
    });
  });

  test("pausing pauses everything, and resuming only what plays", () {
    outputs
      ..setPaused(true)
      ..setPaused(false);
    expect(audio.calls, ["paused true", "paused false"]);
    expect(video.calls, ["paused true", "paused false"]);

    outputs
      ..cast = device
      ..setPaused(false);
    expect(audio.calls.last, "paused true");
    expect(video.calls.last, "paused true");
    expect(device.calls, ["paused false"]);
  });

  test("a seek goes to all of them", () {
    outputs
      ..cast = device
      ..seek(const Duration(seconds: 9));
    for (final List<String> calls in [audio.calls, video.calls, device.calls]) {
      expect(calls, ["seek 9"]);
    }
  });

  test("the volume is that of the engines here", () {
    outputs
      ..cast = device
      ..setVolume(0.5);
    expect(audio.volumes, [0.5]);
    expect(video.volumes, [0.5]);
    expect(device.volumes, isEmpty);
  });

  test("the speed snaps to the closest one, and notifies", () {
    expect(outputs.speed, 1);
    outputs.setSpeed(1.55);
    expect(outputs.speed, 1.5);
    expect(audio.calls, ["speed 1.5"]);
    expect(video.calls, ["speed 1.5"]);
    expect(notified, 1);
    outputs.setSpeed(99);
    expect(outputs.speed, PlaybackOutputs.speeds.last);
  });

  test("the visualization is the audio engine's", () {
    final samples = (Float32List(1), Float32List(1));
    audio.visualizationSamples = samples;
    outputs
      ..startVisualization()
      ..stopVisualization();
    expect(audio.calls, ["start visualization", "stop visualization"]);
    expect(outputs.visualizationSamples, samples);
  });
}

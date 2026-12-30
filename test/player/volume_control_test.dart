import "package:amped/src/player/playback_outputs.dart";
import "package:amped/src/player/volume_control.dart";
import "package:flutter_test/flutter_test.dart";

import "quiet_outputs.dart";

void main() {
  late QuietAudio audio;
  late QuietVideo video;
  late QuietDevice device;
  late PlaybackOutputs outputs;
  late VolumeControl volume;
  late List<double> system;
  late int notified;

  setUp(() {
    audio = QuietAudio();
    video = QuietVideo();
    device = QuietDevice();
    outputs = PlaybackOutputs(audio: audio, video: video);
    system = [];
    notified = 0;
    volume = VolumeControl(outputs: outputs)
      ..onVolumeSet = system.add
      ..addListener(() => notified++);
  });

  test("is kept to 0..255, and goes to the engines and the system", () {
    volume.set(300);
    expect(volume.volume, 255);
    volume.set(-4);
    expect(volume.volume, 0);
    expect(audio.volumes, [1, 0]);
    expect(video.volumes, [1, 0]);
    expect(system, [1, 0]);
    expect(notified, 2);
  });

  test("moves by an amount", () {
    volume
      ..set(100)
      ..by(5);
    expect(volume.volume, 105);
    volume.by(-200);
    expect(volume.volume, 0);
  });

  test("mute brings back the volume from before", () {
    volume
      ..set(120)
      ..toggleMute();
    expect(volume.muted, isTrue);
    expect(audio.volumes.last, 0);
    volume.toggleMute();
    expect(volume.muted, isFalse);
    expect(volume.volume, 120);
  });

  test("the engines stay at full where the system applies the volume", () {
    volume
      ..followsSystemVolume = true
      ..set(51);
    expect(volume.localGain, 1);
    expect(audio.volumes, [1]);
    expect(system, [0.2]);
  });

  group("a level from the system", () {
    test("goes to the device, and not back to the system", () {
      outputs.cast = device;
      volume.systemChanged(0.2);
      expect(volume.volume, 51);
      expect(device.volumes, [0.2]);
      expect(system, isEmpty);
      expect(notified, 1);
    });

    test("that is the volume already does nothing", () {
      volume
        ..systemChanged(200 / 255)
        ..systemChanged(1)
        ..systemChanged(7);
      expect(volume.volume, 255);
      expect(notified, 1);
    });

    test("while casting is given up when the cast ends", () {
      outputs.cast = device;
      volume.systemChanged(0.2);
      device
        ..active = false
        ..report();
      expect(volume.volume, 200);
    });
  });

  group("while casting", () {
    setUp(() {
      device.volume = 0.2;
      outputs.cast = device;
    });

    test("is the device's, which is not told it", () {
      expect(volume.volume, 51);
      expect(system, [0.2]);
      expect(audio.volumes, [0.2]);
      expect(device.volumes, isEmpty);
      expect(notified, 1);
    });

    test("set here, it goes to the device", () {
      volume.set(102);
      expect(device.volumes, [0.4]);
    });

    test("a report that changes nothing does not notify", () {
      device.report();
      expect(notified, 1);
    });

    test("the one from before comes back when the cast ends, once", () {
      volume.set(102);
      device
        ..volume = 0.6
        ..report()
        ..active = false
        ..report();
      expect(volume.volume, 200);
      expect(system.last, 200 / 255);

      volume.set(10);
      device.report();
      expect(volume.volume, 10);
    });

    test("it comes back when the device is taken away", () {
      outputs.cast = null;
      expect(volume.volume, 200);
    });

    for (final (String what, void Function() change) in [
      ("changing", () => device.switching = true),
      ("connecting", () => device.connecting = true),
    ]) {
      test("the one from before waits while the device is $what", () {
        device.active = false;
        change();
        device.report();
        expect(volume.volume, 51);

        device
          ..switching = false
          ..connecting = false
          ..report();
        expect(volume.volume, 200);
      });
    }
  });

  test("a device that says no level leaves the volume alone", () {
    outputs.cast = device;
    expect(volume.volume, 200);
    expect(notified, 0);
  });

  test("the device is not followed once disposed", () {
    outputs.cast = device;
    volume.dispose();
    device
      ..volume = 0.2
      ..report();
    expect(volume.volume, 200);
  });

  group("fading out", () {
    test("takes the engines down to silence, and leaves the volume", () async {
      volume.set(255);
      audio.volumes.clear();
      await volume.fadeOut(isWanted: () => true);
      expect(audio.volumes, hasLength(20));
      expect(audio.volumes.first, 0.95);
      expect(audio.volumes.last, 0);
      expect(video.volumes.last, 0);
      expect(volume.volume, 255);
      expect(notified, 1);
    });

    test("ends when it is no longer wanted", () async {
      await volume.fadeOut(isWanted: () => audio.volumes.length < 3);
      expect(audio.volumes, hasLength(3));
    });
  });
}

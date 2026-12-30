import "dart:typed_data";
import "dart:ui" as ui;

import "package:amped/src/player/webos_video_engine.dart";
import "package:amped/src/player/webos_video_sound.dart";
import "package:flutter_test/flutter_test.dart";
import "package:webos_video/webos_video.dart";

class _Decoder implements VideoDecoder {
  _Decoder(this.info);

  @override
  final VideoInfo info;

  /// The sound still to hand out, in chunks of a tenth of a second.
  int chunks = 0;
  bool picturesDone = false;
  bool pictureDue = false;
  final List<Duration> seeks = [];
  bool closed = false;

  @override
  Uint8List? picture(Duration clock) {
    if (!pictureDue) return null;
    pictureDue = false;
    return Uint8List(info.pictureWidth * info.pictureHeight * 4);
  }

  @override
  Uint8List? sound(int frames) {
    if (chunks == 0) return null;
    chunks--;
    return Uint8List(frames * 4);
  }

  @override
  bool get picturesFinished => picturesDone;

  @override
  void seek(Duration position) => seeks.add(position);

  @override
  void close() => closed = true;
}

class _Sound implements VideoSound {
  int bytes = 0;
  bool ended = false;
  bool closed = false;
  bool paused = false;
  double volume = 1;
  double speed = 1;

  @override
  Duration played = Duration.zero;

  @override
  void add(Uint8List added) => bytes += added.length;

  @override
  void end() => ended = true;

  @override
  void setPaused(bool value) => paused = value;

  @override
  void setVolume(double value) => volume = value;

  @override
  void setSpeed(double value) => speed = value;

  @override
  void close() => closed = true;
}

const VideoInfo _video = VideoInfo(
  length: Duration(seconds: 20),
  hasSound: true,
  width: 4,
  height: 2,
  pictureWidth: 4,
  pictureHeight: 2,
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late _Decoder decoder;
  late List<_Sound> sounds;
  late List<String> opened;
  var finished = 0;

  WebOSVideoEngine engine({VideoInfo info = _video, bool unreadable = false}) {
    decoder = _Decoder(info);
    sounds = [];
    opened = [];
    finished = 0;
    return WebOSVideoEngine(
      tick: null,
      open: (location) async {
        opened.add(location);
        return unreadable ? null : decoder;
      },
      openSound: ({required volume, required speed, required paused}) async {
        final sound = _Sound()
          ..volume = volume
          ..speed = speed
          ..paused = paused;
        sounds.add(sound);
        return sound;
      },
      readPicture: (bytes, width, height) async {
        final recorder = ui.PictureRecorder();
        ui.Canvas(recorder);
        return recorder.endRecording().toImage(width, height);
      },
    );
  }

  Future<Duration?> play(WebOSVideoEngine engine, [String at = "/a.mp4"]) =>
      engine.play(at, volume: 0.5, speed: 1, onFinished: () => finished++);

  test("plays a file and reports its length and size", () async {
    final video = engine();
    expect(await play(video), const Duration(seconds: 20));
    expect(video.active, isTrue);
    expect(video.videoSize, const ui.Size(4, 2));
    expect(opened, ["file:/a.mp4"]);
    expect(sounds.single.volume, 0.5);
  });

  test("leaves an address as it is", () async {
    final video = engine();
    await play(video, "http://localhost:1/a.mkv");
    expect(opened, ["http://localhost:1/a.mkv"]);
  });

  test("a file that can't be read is not loaded", () async {
    final video = engine(unreadable: true);
    expect(await play(video), isNull);
    expect(video.active, isFalse);
    expect(video.videoSize, isNull);
    expect(video.position, Duration.zero);
  });

  test("feeds a second of sound ahead, which is the clock", () async {
    final video = engine();
    decoder.chunks = 100;
    await play(video);
    expect(sounds.single.bytes, videoSoundRate * 4);
    sounds.single.played = const Duration(milliseconds: 500);
    expect(video.position, const Duration(milliseconds: 500));
    video.tick();
    expect(sounds.single.bytes, videoSoundRate * 6);
  });

  test("shows the picture that is due", () async {
    final video = engine();
    await play(video);
    decoder.pictureDue = true;
    video.tick();
    await pumpEventQueue();
    expect(video.picture.value?.width, 4);
    await video.stop();
    expect(video.picture.value, isNull);
    expect(decoder.closed, isTrue);
  });

  test("finishes once, when sound and pictures are over", () async {
    final video = engine();
    decoder.chunks = 2;
    await play(video);
    decoder.picturesDone = true;
    video.tick();
    expect(sounds.single.ended, isTrue);
    expect(finished, 0);
    sounds.single.played = const Duration(milliseconds: 200);
    video
      ..tick()
      ..tick();
    expect(finished, 1);
  });

  test("seeking starts the sound again from there", () async {
    final video = engine();
    await play(video);
    video.seek(const Duration(seconds: 5));
    await pumpEventQueue();
    expect(decoder.seeks, [const Duration(seconds: 5)]);
    expect(sounds.first.closed, isTrue);
    expect(sounds.length, 2);
    sounds.last.played = const Duration(seconds: 1);
    expect(video.position, const Duration(seconds: 6));
  });

  test("seeking does not end a file while its sound restarts", () async {
    final video = engine(
      info: const VideoInfo(length: Duration(seconds: 20), hasSound: true),
    );
    decoder.chunks = 100;
    await play(video);
    video
      ..seek(const Duration(seconds: 5))
      ..tick();
    expect(finished, 0);
  });

  test("passes pause, volume and speed to the sound", () async {
    final video = engine();
    decoder.chunks = 100;
    await play(video);
    video
      ..setPaused(true)
      ..setVolume(0.2)
      ..setSpeed(1.5);
    expect(sounds.single.paused, isTrue);
    expect(sounds.single.volume, 0.2);
    expect(sounds.single.speed, 1.5);
  });

  test("a silent video counts its own position", () async {
    final video = engine(
      info: const VideoInfo(
        length: Duration(seconds: 2),
        hasSound: false,
        width: 4,
        height: 2,
        pictureWidth: 4,
        pictureHeight: 2,
      ),
    );
    await play(video);
    video.setPaused(true);
    final at = video.position;
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(video.position, at);
    expect(sounds, isEmpty);
    video.setPaused(false);
    decoder.picturesDone = true;
    video.tick();
    expect(finished, 1);
  });

  test("has no sound to take out of a file", () async {
    expect(await engine().extractAudio("/a.mp4"), isNull);
  });
}

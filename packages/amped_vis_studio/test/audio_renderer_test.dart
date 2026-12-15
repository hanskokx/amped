import "dart:typed_data";

import "package:amped_preset/amped_preset.dart";
import "package:amped_vis_studio/amped_vis_studio.dart";
import "package:amped_vis_studio/src/preview/renderer_inline.dart";
import "package:amped_vis_studio/src/preview/renderer_isolate.dart";
import "package:flutter_test/flutter_test.dart";

import "support.dart";

const _source =
    "amped-preset 1\nname: Dots\n\n[shape d]\npoints: 16\n"
    "x = i\ny = 0.5\nsize = 0.05\n";

FrameRequest _request({
  int width = 32,
  int height = 24,
  VisTitleMask? mask,
  double time = 0.5,
}) => FrameRequest(
  time: time,
  left: Float32List(1024),
  right: Float32List(1024),
  width: width,
  height: height,
  title: "Artist - Song",
  position: 3,
  length: 100,
  titleAge: 1,
  mask: mask,
);

void main() {
  group("sound", () {
    test("starts on the demo signal, which has a length and moves on", () {
      final audio = StudioAudio();
      expect(audio.source, SoundSource.demo);
      expect(audio.lengthSeconds, greaterThan(0));
      expect(audio.positionSeconds, 0);
      audio.advance(1.5);
      expect(audio.positionSeconds, 1);
      final (left, right) = audio.latest();
      expect(left, hasLength(audioWindow));
      expect(right, hasLength(audioWindow));
      expect(left.any((v) => v != 0), isTrue);
      expect(audio.playing, isNotNull);
      // The demo signal loops.
      audio.advance(audio.lengthSeconds + 0.5);
      expect(audio.position, lessThan(audio.lengthSeconds));
    });

    test("a plain studio can neither hear nor decode nor listen", () async {
      final audio = StudioAudio();
      expect(audio.canHear, isFalse);
      expect(audio.canUseMicrophone, isFalse);
      expect(audio.canFollowApp, isFalse);
      expect(audio.liveTitle, isNull);
      await expectLater(
        audio.loadFile("a.wav", Uint8List(4)),
        throwsUnsupportedError,
      );
      await expectLater(audio.useMicrophone(), throwsUnsupportedError);
      audio
        ..setVolume(0.2)
        ..setPaused(true)
        ..setPaused(true);
      expect(audio.volume, 0.2);
      expect(audio.paused, isTrue);
    });

    test("being heard and being paused tell the host to restart", () async {
      final audio = FakeAudio();
      var told = 0;
      audio.addListener(() => told++);
      await audio.setAudible(true);
      expect(audio.audible, isTrue);
      expect(told, 1);
      expect(audio.restarts, 1);
      audio.setPaused(true);
      expect(audio.restarts, 2);
      audio.setVolume(0.9);
      expect(audio.volumes, [0.9]);
    });

    test("a loaded file replaces the demo, and the demo can return", () async {
      final audio = FakeAudio();
      await audio.loadFile("a.wav", Uint8List(16000));
      expect(audio.source, SoundSource.file);
      expect(audio.fileName, "a.wav");
      expect(audio.lengthSeconds, 2);
      audio.advance(0.5);
      expect(audio.positionSeconds, 0);
      expect(audio.latest().$1, hasLength(audioWindow));

      audio.use(SoundSource.demo);
      expect(audio.source, SoundSource.demo);
      expect(audio.position, 0);
      expect(audio.hasFile, isTrue);
      expect(
        () => audio.use(SoundSource.microphone),
        throwsA(isA<AssertionError>()),
      );
    });

    test("a file shorter than the engine's window is refused", () async {
      final audio = FakeAudio();
      await expectLater(
        audio.loadFile("a.wav", Uint8List(100)),
        throwsStateError,
      );
      expect(audio.hasFile, isFalse);
    });

    test(
      "the microphone and the app's sound have no pictures of their own",
      () async {
        final audio = FakeAudio();
        await audio.useMicrophone();
        expect(audio.micOpen, isTrue);
        expect(audio.positionSeconds, 0);
        expect(audio.lengthSeconds, 0);
        expect(audio.latest().$1.every((v) => v == 0), isTrue);
        audio.use(SoundSource.live);
        expect(audio.micOpen, isFalse);
        expect(audio.positionSeconds, 0);
        expect(audio.latest().$2, hasLength(audioWindow));
      },
    );
  });

  group("the inline renderer", () {
    test("draws the preset", () async {
      final renderer = InlinePreviewRenderer();
      await renderer.load(_source, {});
      final frame = await renderer.frame(_request());
      expect(frame.width, 32);
      expect(frame.height, 24);
      expect(frame.pixels, hasLength(32 * 24 * 4));
      expect(frame.pixels.any((b) => b != 0), isTrue);
      expect(frame.milliseconds, greaterThanOrEqualTo(0));
      // The same size again draws on the same surface; another size on a new.
      expect((await renderer.frame(_request())).width, 32);
      expect((await renderer.frame(_request(width: 16, height: 8))).width, 16);
      renderer.dispose();
    });

    test("a frame before a load, or after abandoning, fails", () async {
      final renderer = InlinePreviewRenderer();
      await expectLater(
        renderer.frame(_request()),
        throwsA(isA<RenderFailure>()),
      );
      await renderer.load(_source, {});
      renderer.abandon();
      await expectLater(
        renderer.frame(_request()),
        throwsA(
          isA<RenderFailure>().having(
            (f) => f.toString(),
            "message",
            "The preset isn't running.",
          ),
        ),
      );
    });

    test("source that doesn't load is a failure with its words", () async {
      final renderer = InlinePreviewRenderer();
      await expectLater(
        renderer.load("amped-preset 1\nbogus", {}),
        throwsA(isA<RenderFailure>()),
      );
    });
  });

  group("the isolate renderer", () {
    test("draws the preset in an isolate of its own", () async {
      final renderer = IsolatePreviewRenderer();
      addTearDown(renderer.dispose);
      await renderer.load(_source, {});
      final frame = await renderer.frame(_request());
      expect(frame.width, 32);
      expect(frame.pixels.any((b) => b != 0), isTrue);
      expect(frame.style, isA<VisTitleStyle>());
      // A change of size, and the title's mask, go through.
      final mask = VisTitleMask(
        title: "Artist - Song",
        alpha: Uint8List(4 * 4),
        width: 4,
        height: 4,
        margin: 1,
      );
      final again = await renderer.frame(
        _request(width: 20, height: 10, mask: mask),
      );
      expect(again.height, 10);
    });

    test("a frame before a load fails, a bad preset fails", () async {
      final renderer = IsolatePreviewRenderer();
      addTearDown(renderer.dispose);
      await expectLater(
        renderer.frame(_request()),
        throwsA(isA<RenderFailure>()),
      );
      await expectLater(
        renderer.load("amped-preset 1\nbogus", {}),
        throwsA(isA<RenderFailure>()),
      );
    });

    test(
      "abandoning answers what was waiting, and it can start again",
      () async {
        final renderer = IsolatePreviewRenderer();
        addTearDown(renderer.dispose);
        await renderer.load(_source, {});
        final waiting = renderer.frame(_request());
        renderer.abandon();
        await expectLater(waiting, throwsA(isA<RenderFailure>()));
        await renderer.load(_source, {});
        expect((await renderer.frame(_request())).width, 32);
      },
    );

    test("PreviewRenderer.create picks one for the platform", () {
      final renderer = PreviewRenderer.create();
      expect(renderer, isA<IsolatePreviewRenderer>());
      renderer.dispose();
    });
  });
}

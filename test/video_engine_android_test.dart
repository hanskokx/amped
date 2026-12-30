import "dart:async";
import "dart:io";

import "package:amped/src/player/video_engine.dart";
import "package:flutter_test/flutter_test.dart";

void main() {
  late Directory folder;

  setUp(() async {
    folder = await Directory.systemTemp.createTemp("amped_font_test");
  });
  tearDown(() => folder.delete(recursive: true));

  test("subtitles are given a copy of the phone's font", () async {
    final system = File("${folder.path}/Roboto-Regular.ttf");
    await system.writeAsBytes([1, 2, 3]);

    final properties = await subtitleFontProperties(folder, system);

    final fonts = properties["sub-fonts-dir"]!;
    expect(properties["sub-font"], "Roboto");
    expect(File("$fonts/Roboto-Regular.ttf").readAsBytesSync(), [1, 2, 3]);
    // Asked again, the copy is there already.
    expect(await subtitleFontProperties(folder, system), properties);
  });

  test("a phone without that font keeps mpv's own settings", () async {
    expect(
      await subtitleFontProperties(folder, File("${folder.path}/none.ttf")),
      isEmpty,
    );
  });

  test("the name kept after a content address is not part of it", () {
    expect(
      playableAddress("content://media/document/video%3A42#clip.mp4"),
      "content://media/document/video%3A42",
    );
    expect(playableAddress("/videos/a #1.mp4"), "/videos/a #1.mp4");
    // An iPhone says where a picked file has gone since.
    expect(
      playableAddress("/old/a.mp4", {"/old/a.mp4": "/new/b.mp4"}),
      "/new/b.mp4",
    );
    // And a folder's files by where the folder is now.
    expect(
      playableAddress("/old/dir/sub/a.mp4", {"/old/dir/": "/new/dir/"}),
      "/new/dir/sub/a.mp4",
    );
  });

  test("lines the copied font cannot draw are drawn by the app", () {
    for (final text in [
      "",
      "Plain line, “quoted” — and Ünïcode…",
      "Ελληνικά, Русский",
    ]) {
      expect(needsDrawnSubtitle(text), isFalse, reason: text);
    }
    for (final text in [
      "日本語",
      "한국어",
      "العربية",
      "עברית",
      "ไทย",
      "हिन्दी",
      "♪ la",
    ]) {
      expect(needsDrawnSubtitle(text), isTrue, reason: text);
    }
  });

  test("the app takes over subtitles, and hands libass back after", () {
    final visible = <bool>[];
    final drawing = SubtitleDrawing(setLibassVisible: visible.add);
    drawing.line("Plain");
    expect(visible, isEmpty);
    expect(drawing.drawn.value, "");

    drawing.line("日本語");
    drawing.line("Plain again");
    // libass may have been shown again meanwhile, by a change of track.
    expect(visible, [false, false]);
    expect(drawing.drawn.value, "Plain again");

    drawing.stop();
    expect(visible.last, isTrue);
    expect(drawing.drawn.value, "");
    visible.clear();
    drawing.stop();
    expect(visible, isEmpty);
  });

  const failure = "Could not open codec.";

  test("a decoder that does not start is retried in software once", () {
    final fallback = DecoderFallback();
    expect(fallback.answer(failure), DecoderAnswer.retry);
    // The first attempt may say it more than once.
    expect(fallback.answer(failure), DecoderAnswer.ignore);
    fallback.reopened();
    expect(fallback.answer(failure), DecoderAnswer.fail);
  });

  test("no fallback where it is not wanted", () {
    final fallback = DecoderFallback(canRetry: false);
    expect(fallback.answer(failure), DecoderAnswer.fail);
  });

  group("the wait for a first picture", () {
    Future<bool> over(PictureWait wait) async {
      var done = false;
      unawaited(wait.done.then((_) => done = true));
      await pumpEventQueue();
      return done;
    }

    test("ends once the picture has a width", () async {
      final wait = PictureWait()..width(null);
      expect(await over(wait), isFalse);
      wait.width(1920);
      expect(await over(wait), isTrue);
    });

    test("ends for a file with sound alone", () async {
      final wait = PictureWait()..tracks(video: 0, audio: 0);
      expect(await over(wait), isFalse);
      wait.tracks(video: 0, audio: 1);
      expect(await over(wait), isTrue);
    });

    test("ends when the video is stopped", () async {
      final wait = PictureWait()..cancel();
      expect(await over(wait), isTrue);
    });
  });

  test("another error is not for the fallback", () {
    expect(DecoderFallback().answer("Failed to open x."), DecoderAnswer.fail);
  });
}

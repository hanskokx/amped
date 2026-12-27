import "dart:io";
import "dart:math";
import "dart:typed_data";

import "package:amped_preset/amped_preset.dart";
import "package:amped_preview_server/picture.dart";
import "package:image/image.dart" as img;
import "package:test/test.dart";

const String source = """
amped-preset 1
name: Ring
title: off

color tint "Color" = #40c0ff

[shape ring]
points: 300
draw: lines
r = 0.5 + bass * 0.2 + rand() * 0.05
x = r * cos(i * tau)
y = r * sin(i * tau)
color = tint
""";

const SharedPreset ring = SharedPreset(source: source);

/// Stands in for a drawing, in the drawing's own isolate. The preset's source
/// says what to do and names the file it leaves its marks in.
Uint8List marking(SharedPreset shared) {
  final [what, path] = shared.source.split("|");
  final marks = File(path);
  void mark(String text) => marks.writeAsStringSync(text, mode: FileMode.append, flush: true);
  if (what == "endless") {
    // Ends by itself, late, so that a drawing nothing stops can't hang a run.
    final watch = Stopwatch()..start();
    while (watch.elapsed < const Duration(seconds: 20)) {
      mark(".");
      sleep(const Duration(milliseconds: 5));
    }
  } else {
    // When it began and ended, in a file of its own: drawings that appended to
    // one file at the same moment could overwrite each other.
    final began = DateTime.now().microsecondsSinceEpoch;
    sleep(const Duration(milliseconds: 100));
    mark("$began ${DateTime.now().microsecondsSinceEpoch}");
  }
  return Uint8List(1);
}

void main() {
  late Directory temp;
  late File marks;

  setUp(() {
    temp = Directory.systemTemp.createTempSync("picture_test");
    marks = File("${temp.path}/marks")..createSync();
  });

  tearDown(() => temp.deleteSync(recursive: true));

  SharedPreset standIn(String what) => SharedPreset(source: "$what|${marks.path}");

  test("a picture is a 1200x630 WebP", () {
    final picture = img.decodeWebP(drawPicture(ring))!;
    expect((picture.width, picture.height), (1200, 630));
  });

  test("the busiest picture there can be stays under what posting apps take", () {
    final random = Random(1);
    final pixels = Uint32List.fromList([
      for (var i = 0; i < pictureWidth * pictureHeight; i++) 0xff000000 | random.nextInt(0x1000000),
    ]);
    final picture = encodePicture(pixels, pictureWidth, pictureHeight);
    expect(picture.length, lessThan(900 * 1000));
    expect(img.decodeWebP(picture)!.width, pictureWidth);
  });

  test("the colors come out as they went in", () {
    final pixels = Uint32List(64)..fillRange(0, 64, 0xff2040e0); // 0xAABBGGRR
    final pixel = img.decodeWebP(encodePicture(pixels, 8, 8))!.getPixel(4, 4);
    expect((pixel.r - 0xe0).abs(), lessThan(4));
    expect((pixel.g - 0x40).abs(), lessThan(4));
    expect((pixel.b - 0x20).abs(), lessThan(4));
  });

  test("the same preset gives the same picture, random parts and all", () {
    expect(drawPicture(ring), drawPicture(ring));
  });

  test("the sender's settings change the picture", () {
    expect(
      drawPicture(const SharedPreset(source: source, values: {"tint": 0xff0000})),
      isNot(drawPicture(ring)),
    );
  });

  test("the title's switch is accepted", () {
    for (final title in [0, 1]) {
      expect(drawPicture(SharedPreset(source: source, values: {"@title": title})), isNotEmpty);
    }
  });

  test("a drawing past its limit is stopped, and its turn goes to the next", () async {
    final painter = Painter(limit: const Duration(seconds: 1), atOnce: 1, draw: marking);
    final slow = painter.paint(standIn("endless"));
    final next = painter.paint(standIn("quick"));
    expect(await slow, isNull);
    expect(await next, isNotNull);
    // Stopped, not left running: it marks no more.
    final length = marks.lengthSync();
    expect(length, greaterThan(2), reason: "it had started");
    await Future<void>.delayed(const Duration(milliseconds: 300));
    expect(marks.lengthSync(), length);
  });

  test("no more than the allowed drawings run at once, and all finish", () async {
    final painter = Painter(draw: marking);
    final files = [for (var i = 0; i < 5; i++) File("${temp.path}/drawing$i")];
    final all = [for (final file in files) painter.paint(SharedPreset(source: "quick|${file.path}"))];
    expect(await Future.wait(all), everyElement(isNotNull));
    final spans = [
      for (final file in files) file.readAsStringSync().split(" ").map(int.parse).toList(),
    ];
    // How many were running as each began.
    final running = [
      for (final [began, _] in spans) spans.where((span) => span[0] <= began && began < span[1]).length,
    ];
    expect(running.reduce(max), 2);
  });

  test("with the queue full, another is turned away at once", () async {
    final lines = <String>[];
    final painter = Painter(atOnce: 1, queue: 1, draw: marking, log: lines.add);
    final first = painter.paint(standIn("quick"));
    final second = painter.paint(standIn("quick"));
    expect(await painter.paint(standIn("quick")), isNull);
    expect(lines, ["turned a picture away: 1 are waiting"]);
    expect(await Future.wait([first, second]), everyElement(isNotNull));
  });

  test("each drawing's time, and giving one up, is logged", () async {
    final lines = <String>[];
    await Painter(log: lines.add).paint(ring);
    await Painter(limit: const Duration(milliseconds: 1), log: lines.add).paint(ring);
    expect(lines, [matches(r"^drew a picture in \d+ ms$"), matches(r"^gave up a picture after \d+ ms$")]);
  });

  test("a preset that does not parse has no picture", () async {
    expect(await Painter().paint(const SharedPreset(source: "nonsense")), isNull);
  });
}

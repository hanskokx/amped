import "dart:async";
import "dart:collection";
import "dart:io";
import "dart:isolate";
import "dart:math";
import "dart:typed_data";

import "package:amped_preset/amped_preset.dart";
import "package:image/image.dart" as img;

const int pictureWidth = 1200;
const int pictureHeight = 630;

/// Bluesky takes no card picture over a million bytes, so one stays under it.
const int _maxBytes = 900 * 1000;

/// The frames drawn, at [_rate] a second: the picture is the preset 4 seconds
/// after it started.
const int _frames = 120;
const int _rate = 30;

/// The preset of [shared], with its sender's settings, playing the demo sound.
/// The same preset gives the same bytes. Throws a [PresetError] when it does
/// not parse.
Uint8List drawPicture(SharedPreset shared) {
  var now = Duration.zero;
  final plugin = PresetVisPlugin("shared", Preset.parse(shared.source, random: Random(1)), clock: () => now)
    ..loadConfig({
      for (final MapEntry(:key, :value) in shared.values.entries)
        key: key == PresetVisPlugin.titleKey ? value != 0 : value,
    });
  final module = plugin.modules.first..init(_Silent());
  final sound = demoSignal();
  final surface = VisSurface(pictureWidth, pictureHeight);
  for (var frame = 0; frame < _frames; frame++) {
    now = Duration(microseconds: frame * Duration.microsecondsPerSecond ~/ _rate);
    // The sound from 4 seconds into the loop, where it is busy.
    final end = sound.sampleRate * 4 + frame * (sound.sampleRate ~/ _rate);
    module.render(
      VisFrame.analyze(
        Float32List.sublistView(sound.left, end - VisFrame.windowSize, end),
        Float32List.sublistView(sound.right, end - VisFrame.windowSize, end),
      ),
      surface,
    );
  }
  return encodePicture(surface.pixels, pictureWidth, pictureHeight);
}

/// [pixels] (`0xAABBGGRR` words, row by row) as a lossy WebP, at a lower quality
/// where the picture is too busy to fit in [_maxBytes] at a high one.
Uint8List encodePicture(Uint32List pixels, int width, int height) {
  final picture = img.Image.fromBytes(
    width: width,
    height: height,
    bytes: pixels.buffer,
    bytesOffset: pixels.offsetInBytes,
    numChannels: 4,
    // Every pixel is opaque, so there is no transparency to keep.
  ).convert(numChannels: 3);
  var quality = 90;
  Uint8List encode() => img.WebPEncoder(lossless: false, quality: quality).encode(picture);
  var bytes = encode();
  while (bytes.length > _maxBytes && quality > 20) {
    quality -= 20;
    bytes = encode();
  }
  return bytes;
}

/// A player with no song.
class _Silent implements VisContext {
  @override
  String get title => "";

  @override
  int get positionSeconds => 0;

  @override
  int get lengthSeconds => 0;
}

/// Draws pictures apart from the server's own isolate, a few at a time, and
/// gives up on one that takes too long. A preset is a stranger's program.
class Painter {
  Painter({
    this.limit = const Duration(seconds: 8),
    this.atOnce = 2,
    this.queue = 4,
    this.draw = drawPicture,
    void Function(String line)? log,
  }) : _log = log ?? stdout.writeln;

  final Duration limit;
  final int atOnce;

  /// How many may wait for a turn. A turn is kept for a drawing whose asker
  /// has left, so an endless line would keep every later one waiting.
  final int queue;

  final void Function(String line) _log;

  /// What draws a picture, in an isolate of its own: a top-level or static
  /// function, so that it can be sent there.
  final Uint8List Function(SharedPreset shared) draw;

  final Queue<Completer<void>> _waiting = Queue();

  int _drawing = 0;

  /// The picture of [shared], or null when it can't be drawn in time or too
  /// many are already waiting.
  Future<Uint8List?> paint(SharedPreset shared) async {
    if (_drawing < atOnce) {
      _drawing++;
    } else if (_waiting.length >= queue) {
      _log("turned a picture away: ${_waiting.length} are waiting");
      return null;
    } else {
      final turn = Completer<void>();
      _waiting.add(turn);
      await turn.future;
    }
    try {
      return await _apart(shared);
    } finally {
      // The turn passes on, or is given back.
      if (_waiting.isEmpty) {
        _drawing--;
      } else {
        _waiting.removeFirst().complete();
      }
    }
  }

  Future<Uint8List?> _apart(SharedPreset shared) async {
    final port = ReceivePort();
    Isolate? isolate;
    final watch = Stopwatch()..start();
    try {
      // An error, or an exit with nothing sent, arrives on the same port.
      isolate = await Isolate.spawn(
        _draw,
        (draw, shared, port.sendPort),
        onError: port.sendPort,
        onExit: port.sendPort,
      );
      final answer = await port.first.timeout(limit);
      if (answer is! Uint8List) return null;
      _log("drew a picture in ${watch.elapsedMilliseconds} ms");
      return answer;
    } on TimeoutException {
      _log("gave up a picture after ${watch.elapsedMilliseconds} ms");
      return null;
    } finally {
      isolate?.kill(priority: Isolate.immediate);
      port.close();
    }
  }

  static void _draw((Uint8List Function(SharedPreset), SharedPreset, SendPort) message) {
    final (draw, shared, port) = message;
    Uint8List? picture;
    try {
      picture = draw(shared);
    } on Object {
      // Whatever is wrong with it, it has no picture.
    }
    Isolate.exit(port, picture);
  }
}

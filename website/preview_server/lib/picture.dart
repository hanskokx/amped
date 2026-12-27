import "dart:async";
import "dart:collection";
import "dart:isolate";
import "dart:math";
import "dart:typed_data";

import "package:amped_preset/amped_preset.dart";

import "png.dart";

const int pictureWidth = 1200;
const int pictureHeight = 630;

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
  return encodePng(surface.pixels, pictureWidth, pictureHeight);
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
  Painter({this.limit = const Duration(seconds: 8), this.atOnce = 2});

  final Duration limit;
  final int atOnce;

  final Queue<Completer<void>> _waiting = Queue();

  /// How many drawings are running.
  int get drawing => _drawing;
  int _drawing = 0;

  /// The picture of [shared], or null when it can't be drawn in time.
  Future<Uint8List?> paint(SharedPreset shared) async {
    if (_drawing < atOnce) {
      _drawing++;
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
    try {
      // An error, or an exit with nothing sent, arrives on the same port.
      isolate = await Isolate.spawn(_draw, (shared, port.sendPort), onError: port.sendPort, onExit: port.sendPort);
      final answer = await port.first.timeout(limit);
      return answer is Uint8List ? answer : null;
    } on TimeoutException {
      return null;
    } finally {
      isolate?.kill(priority: Isolate.immediate);
      port.close();
    }
  }

  static void _draw((SharedPreset, SendPort) message) {
    final (shared, port) = message;
    Uint8List? picture;
    try {
      picture = drawPicture(shared);
    } on Object {
      // Whatever is wrong with it, it has no picture.
    }
    Isolate.exit(port, picture);
  }
}

/// Renders presets with fixed sound, time and random numbers, and prints the
/// pictures, so that a run on the Dart VM and one compiled to JavaScript can
/// be compared. `web_parity_test.dart` runs [renderCases] both ways. It has
/// nothing a web build can't have.
library;

import "dart:convert";
import "dart:math";
import "dart:typed_data";

import "package:amped_preset/amped_preset.dart";

/// A preset to render, as [name], at a size and with a configuration.
class Case {
  const Case(
    this.name,
    this.source, {
    this.width = 160,
    this.height = 90,
    this.frames = 240,
    this.config,
  });

  final String name;
  final String source;
  final int width;
  final int height;
  final int frames;
  final Map<String, int>? config;
}

/// Every how many frames a whole picture is printed.
const int _every = 30;

/// The frame on which the title's letters melt in.
const int _melt = 125;

class _Context implements VisContext {
  @override
  String get title => "Parity Song";
  @override
  int positionSeconds = 0;
  @override
  int get lengthSeconds => 200;
}

/// The next of a short list of numbers worked out from whole numbers alone,
/// so that both platforms are given exactly the same sound. (`sin` can differ
/// in its last bit between them.)
class _Sound {
  int _noise = 12345;
  int _at = 0;

  static double _triangle(int at, int period) {
    final place = at % period / period;
    return place < 0.5 ? place * 4 - 1 : 3 - place * 4;
  }

  (Float32List, Float32List) next() {
    final left = Float32List(VisFrame.windowSize);
    final right = Float32List(VisFrame.windowSize);
    // 735 samples a frame, as at 44.1 kHz and 60 frames a second.
    for (var i = 0; i < left.length; i++) {
      final at = _at + i;
      _noise = (_noise * 75 + 74) % 65537;
      final noise = _noise / 32768 - 1;
      // A kick twice a second.
      final since = at % 22050;
      final kick = since < 6000 ? (1 - since / 6000) : 0.0;
      final low = _triangle(at, 700) * kick * 0.7;
      left[i] = low + _triangle(at, 100) * 0.2 + noise * 0.08;
      right[i] = low + _triangle(at, 23) * 0.15 - noise * 0.08;
    }
    _at += 735;
    return (left, right);
  }
}

/// Letters to melt: blocks, as text can't be drawn here.
VisTitleMask _mask(int width) {
  final w = max(1, width ~/ 2), h = 8;
  return VisTitleMask(
    title: "Parity Song",
    alpha: Uint8List.fromList([
      for (var i = 0; i < w * h; i++) (i % 7 < 4) ? 255 : (i % 3) * 60,
    ]),
    width: w,
    height: h,
    margin: 2,
  );
}

/// A line for each case's pictures: its name, a frame, a checksum of every
/// picture so far, and the picture in base64.
void renderCases(List<Case> cases, void Function(String line) print) {
  for (final each in cases) {
    var time = Duration.zero;
    final preset = Preset.parse(each.source, random: Random(1234));
    final plugin = PresetVisPlugin("parity", preset, clock: () => time);
    plugin.loadConfig({...?each.config, PresetVisPlugin.titleKey: true});
    final module = plugin.modules.single as VisTitledModule;
    final context = _Context();
    module
      ..init(context)
      ..titleMask = _mask(each.width);
    final surface = VisSurface(each.width, each.height);
    final sound = _Sound();
    var sum = 1;
    var mix = 0;
    for (var frame = 0; frame < each.frames; frame++) {
      final (left, right) = sound.next();
      context.positionSeconds = frame ~/ 60;
      // The title shows, then melts from the frame [_melt].
      module.titleAge = (frame + 120 - _melt) / 60;
      module.render(VisFrame.analyze(left, right), surface);
      time += const Duration(microseconds: 16667);
      final bytes = surface.pixels.buffer.asUint8List();
      for (var i = 0; i < bytes.length; i++) {
        sum = (sum + bytes[i]) % 65521;
        mix = (mix + sum) % 65521;
      }
      if (frame % _every == _every - 1 || frame < 3) {
        final style = module.titleStyle;
        print(
          "${each.name}|$frame|$sum-$mix|"
          "${style.color},${(style.x * 1e6).round()},"
          "${(style.y * 1e6).round()},${(style.alpha * 1e6).round()}|"
          "${base64Encode(bytes)}",
        );
      }
    }
  }
}

String _warp(
  String sx,
  String sy, {
  String grid = "32x24",
  String fade = "1",
}) =>
    """
amped-preset 1
name: Warp
[frame]
fade = $fade
background = rgb(0.1, 0.2, 0.3)
[warp]
grid: $grid
sx = $sx
sy = $sy
[shape s]
points: 96
draw: dots
x = (n % 12) / 6 - 0.95
y = floor(n / 12) / 4 - 0.9
size = 0.15
color = hsv(i, 0.9, 1)
visible = frame % 20 < 3
""";

/// Warps that send colors from far outside the picture, from just outside and
/// just inside its edges, and from places too large for 32 bits once in the
/// canvas's fixed point (65536 to a pixel).
List<Case> extremeCases() => [
  for (final (name, sx, sy) in const [
    ("identity", "x", "y"),
    ("grow", "x * 0.97", "y * 0.97"),
    ("shrink", "x * 1.04", "y * 1.04"),
    ("left-edge", "x - pixel * 0.49", "y"),
    ("left-past", "x - pixel * 0.51", "y"),
    ("far-left", "x - 3", "y"),
    ("far-right", "x + 3", "y + 3"),
    ("wraps-32-bits", "x + pixel * 65536", "y"),
    ("wraps-32-bits-back", "x - pixel * 65536 + pixel", "y - pixel * 65536"),
    ("huge", "x * 1000000", "y * 1000000"),
    ("past-clamp", "x * 10 ^ 30", "-y * 10 ^ 30"),
    ("poles", "x + 0.01 / (x - 0.13)", "y + 0.01 / (y - 0.07)"),
    ("noise", "x + (rand() - 0.5) * 8", "y + (rand() - 0.5) * 8"),
    ("big-noise", "x + (rand() - 0.5) * 100000", "y"),
    ("alternating", "if(x > 0, 10 ^ 9, -(10 ^ 9))", "y * 0.99"),
  ])
    for (final grid in const ["2x2", "64x48"])
      Case("warp-$name-$grid", _warp(sx, sy, grid: grid), frames: 90),
  for (final (width, height) in const [(1, 1), (2, 3), (3, 200), (257, 2)])
    Case(
      "warp-size-${width}x$height",
      _warp("x * 0.9 + 0.02", "y * 1.1", fade: "0.93"),
      width: width,
      height: height,
      frames: 90,
    ),
  const Case("wild-shapes", """
amped-preset 1
name: Wild
[init]
a = 0
[frame]
a += dt
fade = 0.9
dim = 0.004
title_color = hsv(a * 10 ^ 12, 2, -1) 
title_x = 10 ^ 300
[palette]
color = mix(rgb(i, i * i, 9), hsv(i * -7.3, 1, 1), i % 0.4)
[shape lines]
points: 200
size = if(n % 3, 10 ^ 20, -1)
alpha = rand() * 3 - 1
x = if(n % 7, (rand() - 0.5) * 10 ^ (n % 14), 1 / (n - 100))
y = tan(n) * 10 ^ (n % 9)
color = select(n % 5 - 1, rgb(1, 0, 0), rgb(0, 1, 0), mix(rgb(1,1,1), rgb(0,0,0), rand()))
[shape dots]
points: 200
draw: dots
blend: add
trail: off
keep: v
v += rand() - 0.5
x = v % 1.7
y = pow(-2, n % 5) / 17 + round(v - 0.5) / 9 + asin(2) + sqrt(-v)
size = spec(i * 9 - 4) + wave(-i) * 0.1
alpha = 0.5
"""),
  const Case("wild-numbers", """
amped-preset 1
name: Numbers
[frame]
fade = 1
big = 10 ^ 18 + frame
m = big % 1000003
f = floor(big / 7) % 11
s = select(10 ^ 40, 1, 2, 3) + select(-10 ^ 40, 4, 5, 6)
[shape n]
points: 64
draw: dots
size = 0.04
x = mix(-xmax, xmax, i)
y = fract(m * i / 1000 + f * 0.01 + s * 0.001 + (-7 % 3) * 0.02 + round(-2.5 * i) * 0.01)
color = hsv(m * i, 1, 1)
"""),
];

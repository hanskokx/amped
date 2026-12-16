import "dart:typed_data";

import "package:amped_vis/amped_vis.dart";
import "package:flutter_test/flutter_test.dart";

Uint8List _wave(int Function(int x) at) => Uint8List.sublistView(
  Int8List.fromList([for (var x = 0; x < 75; x++) at(x)]),
);

List<int> _pixels(
  ClassicVisRenderer renderer,
  int width,
  int height,
  bool shade,
) => [
  for (var y = 0; y < height; y++)
    for (var x = 0; x < width; x++) renderer.pixelAt(x, y, windowShade: shade),
];

void main() {
  test("options copy and keep what they are not told to change", () {
    const options = ClassicVisOptions();
    final other = options.copyWith(
      mode: ClassicVisMode.oscilloscope,
      analyzerStyle: AnalyzerStyle.fire,
      thinBands: true,
      scopeStyle: ScopeStyle.solid,
      peaks: false,
      falloff: 4,
      peakFalloff: 3,
      refresh: 4,
    );
    expect(other.mode, ClassicVisMode.oscilloscope);
    expect(other.analyzerStyle, AnalyzerStyle.fire);
    expect(other.thinBands, isTrue);
    expect(other.scopeStyle, ScopeStyle.solid);
    expect(other.peaks, isFalse);
    expect([other.falloff, other.peakFalloff, other.refresh], [4, 3, 4]);
    final same = options.copyWith();
    expect(same.mode, options.mode);
    expect(same.falloff, options.falloff);
  });

  test("every scope style draws the wave in the colors of its height", () {
    final wave = _wave((x) => x.isEven ? 12 : -12);
    final pictures = <ScopeStyle, List<int>>{};
    for (final style in ScopeStyle.values) {
      final renderer = ClassicVisRenderer();
      renderer.render(
        wave,
        ClassicVisOptions(mode: ClassicVisMode.oscilloscope, scopeStyle: style),
        windowShade: false,
        draw: true,
      );
      pictures[style] = _pixels(renderer, 75, 16, false);
      expect(pictures[style]!.any((p) => p >= 18), isTrue, reason: "$style");
    }
    expect(pictures[ScopeStyle.dots], isNot(pictures[ScopeStyle.lines]));
    expect(pictures[ScopeStyle.lines], isNot(pictures[ScopeStyle.solid]));
    // A wave that falls, for the lines going down.
    final falling = _wave((x) => 10 - x ~/ 4);
    final renderer = ClassicVisRenderer();
    renderer.render(
      falling,
      const ClassicVisOptions(mode: ClassicVisMode.oscilloscope),
      windowShade: false,
      draw: true,
    );
    expect(_pixels(renderer, 75, 16, false).any((p) => p >= 18), isTrue);
    // A scope cycle that isn't drawn changes nothing.
    final before = _pixels(renderer, 75, 16, false);
    renderer.render(
      wave,
      const ClassicVisOptions(mode: ClassicVisMode.oscilloscope),
      windowShade: false,
      draw: false,
    );
    expect(_pixels(renderer, 75, 16, false), before);
  });

  test("the window shade draws a small spectrum and scope", () {
    final loud = Uint8List(75)..fillRange(0, 75, 15);
    for (final thin in [false, true]) {
      final renderer = ClassicVisRenderer();
      final options = ClassicVisOptions(
        thinBands: thin,
        analyzerStyle: AnalyzerStyle.fire,
      );
      renderer.render(loud, options, windowShade: true, draw: true);
      expect(_pixels(renderer, 38, 5, true).any((p) => p > 1), isTrue);
      renderer.render(Uint8List(75), options, windowShade: true, draw: true);
    }
    for (final style in ScopeStyle.values) {
      final renderer = ClassicVisRenderer();
      for (final wave in [
        _wave((x) => x.isEven ? 7 : -7),
        _wave((x) => 7 - x ~/ 5),
        _wave((x) => x ~/ 5 - 7),
      ]) {
        renderer.render(
          wave,
          ClassicVisOptions(
            mode: ClassicVisMode.oscilloscope,
            scopeStyle: style,
          ),
          windowShade: true,
          draw: true,
        );
      }
      expect(_pixels(renderer, 38, 5, true).any((p) => p == 18), isTrue);
      renderer.render(
        _wave((x) => 0),
        const ClassicVisOptions(mode: ClassicVisMode.oscilloscope),
        windowShade: true,
        draw: false,
      );
    }
  });

  test("the analyzer styles color the bars differently", () {
    final loud = Uint8List(75)..fillRange(0, 75, 8);
    final seen = <List<int>>[];
    for (final style in AnalyzerStyle.values) {
      final renderer = ClassicVisRenderer();
      renderer.render(
        loud,
        ClassicVisOptions(analyzerStyle: style, peaks: false),
        windowShade: false,
        draw: true,
      );
      seen.add(_pixels(renderer, 75, 16, false));
    }
    expect(seen[0], isNot(seen[1]));
    expect(seen[0], isNot(seen[2]));
  });

  test(
    "a cycle returns a picture only when it draws, silent without sound",
    () {
      final renderer = ClassicVisRenderer();
      final tone = Float32List.fromList([
        for (var i = 0; i < 1024; i++) (i % 64 < 32) ? 0.5 : -0.5,
      ]);
      const spectrum = ClassicVisOptions();
      final picture = renderer.cycle(
        tone,
        tone,
        spectrum,
        windowShade: false,
        draw: true,
      )!;
      expect(
        [for (var x = 0; x < 76; x++) picture.pixelAt(x, 15)].any((p) => p > 1),
        isTrue,
      );
      expect(
        renderer.cycle(tone, tone, spectrum, windowShade: false, draw: false),
        isNull,
      );
      final scope = renderer.cycle(
        tone,
        tone,
        const ClassicVisOptions(mode: ClassicVisMode.oscilloscope),
        windowShade: false,
        draw: true,
      )!;
      expect(
        [for (var y = 0; y < 16; y++) scope.pixelAt(10, y)].any((p) => p >= 18),
        isTrue,
      );
      final silent = renderer.cycle(
        null,
        null,
        spectrum,
        windowShade: true,
        draw: true,
      )!;
      expect(silent.buffer, hasLength(152 * 32));
      renderer.reset();
      expect(renderer.snapshot().buffer.every((p) => p == 0), isTrue);
    },
  );
}

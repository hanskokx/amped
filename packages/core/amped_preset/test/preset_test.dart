import "dart:io";
import "dart:math";
import "dart:typed_data";

import "package:amped_preset/amped_preset.dart";
import "package:amped_preset/src/preset.dart" show PresetSlots;
import "package:test/test.dart";

/// The presets that come with Amped, in this package's folder.
const String _presets = "assets/visualizers";

class _Context implements VisContext {
  @override
  String get title => "";
  @override
  int get positionSeconds => 5;
  @override
  int get lengthSeconds => 100;
}

class _Titled implements VisContext {
  @override
  String get title => "3. Song";
  @override
  int get positionSeconds => 65;
  @override
  int get lengthSeconds => 200;
}

const String _minimalShape = "[shape s]\npoints: 1\n";

String _preset(String body) => "amped-preset 1\nname: Test\n$body";

PresetError _errorOf(String source) {
  try {
    Preset.parse(source);
  } on PresetError catch (error) {
    return error;
  }
  fail("Loaded:\n$source");
}

/// Evaluates [expression] in `[frame]`.
double _number(String expression) {
  final preset = Preset.parse(
    _preset("[frame]\nresult = $expression\n$_minimalShape"),
  );
  preset.frame!.run(preset.memory);
  return preset.memory.values[preset.frame!.statements.last.slot];
}

/// A frame of a loud tone, with a deeper one under it that reaches the lowest
/// value of the spectrum.
VisFrame _tone([double amplitude = 0.8]) {
  const length = VisFrame.windowSize;
  final samples = Float32List(length);
  for (var i = 0; i < length; i++) {
    samples[i] =
        amplitude *
        (0.7 * sin(i * 2 * pi * 6 / length) + 0.3 * sin(i * 2 * pi / length));
  }
  return VisFrame.analyze(samples, samples);
}

/// Runs a preset for [frames] frames, 1/60 s apart.
VisSurface _run(
  String source, {
  int width = 100,
  int height = 100,
  int frames = 1,
  VisFrame? audio,
  Object? config,
}) {
  var time = Duration.zero;
  final plugin = PresetVisPlugin(
    "test",
    Preset.parse(source, random: Random(1)),
    clock: () => time,
  )..loadConfig(config);
  final module = plugin.modules.single..init(_Context());
  final surface = VisSurface(width, height);
  for (var i = 0; i < frames; i++) {
    module.render(audio ?? VisFrame.silent(), surface);
    time += const Duration(microseconds: 16667);
  }
  return surface;
}

/// The pixel at ([x], [y]) as `0xRRGGBB`.
int _rgbAt(VisSurface surface, int x, int y) {
  final p = surface.pixels[y * surface.width + x];
  return (p & 0xff) << 16 | (p & 0xff00) | (p >> 16 & 0xff);
}

int _lit(VisSurface surface) =>
    surface.pixels.where((p) => p != 0xff000000).length;

/// A dot in the middle on the first frame only, then a picture that is kept.
String _feedback(String frame, [String warp = ""]) => _preset(
  "[frame]\n$frame\n$warp"
  "[shape s]\npoints: 1\ndraw: dots\nsize = 0.2\nvisible = frame == 0\n",
);

void main() {
  group("expressions", () {
    final cases = <String, double>{
      "1 + 2 * 3": 7,
      "(1 + 2) * 3": 9,
      "-2 ^ 2": -4,
      "2 ^ -1": 0.5,
      "2 ^ 3 ^ 2": 512,
      "10 - 4 - 3": 3,
      "1 / 0": 0,
      "5 % 0": 0,
      "sqrt(-1)": 0,
      "log(0)": 0,
      "exp(10000)": 0,
      "-1 % 3": 2,
      "1 % -3": -2,
      "round(-2.5)": -3,
      "fract(-0.25)": 0.75,
      "1 < 2": 1,
      "not 1 == 2": 1,
      "0 or 2": 1,
      "1 and 0": 0,
      "if(1, 2, 3)": 2,
      "clamp(5, 0, 1)": 1,
      "mix(2, 4, 0.5)": 3,
      "smoothstep(0, 0, 1)": 0,
      "min(3, max(1, 2))": 2,
      "step(1, 0.5)": 0,
    };
    cases.forEach((expression, expected) {
      test(expression, () => expect(_number(expression), expected));
    });

    test("only the chosen side of if, and and or is computed", () {
      // rand() would move the generator on.
      final a = Preset.parse(
        _preset(
          "[frame]\nu = if(0, rand(), 0) + (0 and rand()) + (1 or rand())\n"
          "v = rand()\n$_minimalShape",
        ),
        random: Random(7),
      );
      a.frame!.run(a.memory);
      expect(
        a.memory.values[a.frame!.statements.last.slot],
        Random(7).nextDouble(),
      );
    });

    test("a line goes on while a parenthesis is open", () {
      expect(_number("max(1, // one\n  2)"), 2);
    });
  });

  group("errors", () {
    final cases = <String, String>{
      "[frame]\nspin += 1\n$_minimalShape": "read before it has a value",
      "[frame]\na = b\n$_minimalShape": 'Nothing is called "b"',
      "[frame]\na = 1\na = rgb(1,1,1)\n$_minimalShape": "holds a number",
      "[frame]\na = rgb(1,1,1) + 1\n$_minimalShape": "needs numbers",
      "[frame]\na = 1 < 2 < 3\n$_minimalShape": "can't be chained",
      "[frame]\ntime = 1\n$_minimalShape": "read-only",
      "[frame]\nsx = 1\n$_minimalShape": "can't be used as a name",
      "[frame]\na = nope(1)\n$_minimalShape": "no function",
      "[frame]\na = sin(1, 2)\n$_minimalShape": "takes 1 argument",
      "[frame]\na = 1 +\n$_minimalShape": "ends too soon",
      "[frame]\na = 1 ; 2\n$_minimalShape": "not part of the language",
      "[frame]\na = 1\n[shape s]\npoints: 2\na = 2\n": "shared",
      "[shape s]\nx = 1\n": 'needs a "points:"',
      "[shape s]\npoints: 5000\n": "1 to 4096",
      "[shape s]\nx = 1\npoints: 5\n": "come before its code",
      "[warp]\ngrid: 65x2\n$_minimalShape": "2x2 to 64x48",
      'slider size "S" 0..1 = 0\n$_minimalShape': "can't be used as a name",
      'slider a "A" 5..1 = 2\n$_minimalShape': "go upwards",
      "colour: red\n$_minimalShape": 'no "colour:" line',
      "": "at least one [shape]",
      "[frame]\na = ${"(" * 100}1${")" * 100}\n$_minimalShape":
          "nested too deeply",
      "[frame]\na = ${"-" * 100}1\n$_minimalShape": "nested too deeply",
      "[frame]\na = ${List.filled(400, "1").join("+")}\n$_minimalShape":
          "too long",
      "[frame]\na = 1${"0" * 400}\n$_minimalShape": "too large",
    };
    cases.forEach((body, message) {
      test(message, () {
        expect(_errorOf(_preset(body)).message, contains(message));
      });
    });

    test("an error gives its line and column", () {
      final error = _errorOf(
        _preset("[frame]\n  a = 1 + oops\n$_minimalShape"),
      );
      expect((error.line, error.column), (4, 11));
    });

    test("a newer version, a huge file and no version are refused", () {
      expect(
        _errorOf("amped-preset 2\nname: x\n").message,
        contains("newer Amped"),
      );
      expect(_errorOf("name: x\n").message, contains("first line"));
      expect(
        _errorOf(_preset("//${"x" * 70000}\n$_minimalShape")).message,
        contains("64 KiB"),
      );
    });

    test("too many operations", () {
      final sum = List.filled(100, "i").join("+");
      final error = _errorOf(
        _preset("[shape s]\npoints: 4096\nx = $sum\ny = $sum\n"),
      );
      expect(error.message, contains("over the limit"));
      expect(error.message, contains("[shape s]"));
    });

    test("operations are counted from the source", () {
      // [frame]: read, +, assignment (3), and a compound assignment of 3
      // with a read (4). The shape: one assignment, twice.
      final preset = Preset.parse(
        _preset(
          "[frame]\na = time + 1\na += time\n[shape s]\npoints: 2\nx = 1\n",
        ),
      );
      expect(preset.operations, 3 + 4 + 2);
    });
  });

  test("preset files are known by .ampvis alone, in either case", () {
    expect(Preset.isPresetFile("/a b/c.ampvis"), isTrue);
    expect(Preset.isPresetFile("C:\\x\\Y.AMPVIS"), isTrue);
    for (final name in ["a.wsz", "ampvis", "a.ampvis.txt", "a.avz", "a.aviz"]) {
      expect(Preset.isPresetFile(name), isFalse, reason: name);
    }
  });

  test("information keeps a web address", () {
    final preset = Preset.parse(
      _preset("description: See https://example.com\n$_minimalShape"),
    );
    expect(preset.description, "See https://example.com");
  });

  test("controls become settings, saved and restored by id", () {
    final source = _preset(
      'slider a "A" -5..5 = 1\ntoggle b "B" = on\n'
      'choice c "C" "x" | "y" = "y"\ncolor d "D" = #102030\n$_minimalShape',
    );
    final plugin = PresetVisPlugin.parse("p", source);
    final settings = plugin.modules.single.settings;
    expect(settings, hasLength(4));
    (settings[0] as VisSliderSetting).onChanged(4);
    Map<String, Object> config(int a, int b) => {
      "a": a,
      "b": b,
      "c": 1,
      "d": 0x102030,
      PresetVisPlugin.titleKey: false,
    };
    expect(plugin.saveConfig(), config(4, 1));
    // A value that no longer fits gives way to the default.
    plugin.loadConfig({"a": 99, "b": 0, "c": "no"});
    expect(plugin.saveConfig(), config(1, 0));
  });

  group("drawing", () {
    test("the background, and y goes up", () {
      final surface = _run(
        _preset(
          "[frame]\nbackground = rgb(0, 0, 1)\n[shape s]\npoints: 1\n"
          "draw: dots\ny = 0.5\ncolor = rgb(1, 0, 0)\nsize = 0.1\n",
        ),
      );
      expect(_rgbAt(surface, 0, 0), 0x0000ff);
      expect(_rgbAt(surface, 50, 25), 0xff0000);
      expect(_rgbAt(surface, 50, 75), 0x0000ff);
    });

    test("a line spans the picture, and move breaks it", () {
      final line = _preset("[shape s]\npoints: 2\nx = mix(-0.5, 0.5, i)\n");
      expect(_lit(_run(line)), 50);
      expect(_lit(_run("${line}move = 1\n")), 0);
      expect(_lit(_run("${line}visible = n == 0\n")), 0);
    });

    test("far-off points are clipped", () {
      final surface = _run(
        _preset("[shape s]\npoints: 2\nx = mix(-10 ^ 300, 10 ^ 300, i)\n"),
      );
      expect(_lit(surface), 100);
    });

    test("drawing stops at the paint limit", () {
      final surface = _run(
        _preset(
          "[shape s]\npoints: 4096\ndraw: dots\nblend: add\nsize = 0.2\n"
          "color = rgb(0.01, 0, 0)\n",
        ),
      );
      // 8 pictures' worth of a dot of about 79 pixels.
      expect(_rgbAt(surface, 50, 50), lessThanOrEqualTo(0xff0000));
      expect(_lit(surface), lessThan(100));
    });

    test("with no fade, nothing is left of the last frame", () {
      expect(_lit(_run(_feedback("fade = 0"), frames: 2)), 0);
    });

    test("a fade of 1 keeps the picture exactly", () {
      final first = _run(_feedback("fade = 1"));
      final later = _run(_feedback("fade = 1"), frames: 30);
      expect(later.pixels, first.pixels);
    });

    test("an identity warp keeps the picture exactly", () {
      final source = _feedback("fade = 1", "[warp]\ngrid: 7x5\n");
      expect(
        _run(source, width: 101, height: 77, frames: 30).pixels,
        _run(source, width: 101, height: 77).pixels,
      );
    });

    test("trails disappear completely, also toward a color", () {
      final black = _run(_feedback("fade = 0.99"), frames: 300);
      expect(_lit(black), 0);
      final blue = _run(
        _feedback("fade = 0.99\nbackground = rgb(0, 0, 1)"),
        frames: 300,
      );
      expect(blue.pixels.toSet(), {0xffff0000});
    });

    test("the warp moves the picture", () {
      // Each point takes its color from the left, so the dot moves right.
      final surface = _run(
        _feedback("fade = 1", "[warp]\nsx = x - 0.04\n"),
        frames: 11,
      );
      expect(_rgbAt(surface, 70, 50), isNot(0));
      expect(_rgbAt(surface, 50, 50), 0);
    });

    test("a change of size scales the previous picture", () {
      var time = Duration.zero;
      final module = PresetVisPlugin(
        "p",
        Preset.parse(_feedback("fade = 1")),
        clock: () => time,
      ).modules.single..init(_Context());
      module.render(VisFrame.silent(), VisSurface(100, 100));
      time += const Duration(milliseconds: 16);
      final larger = VisSurface(200, 200);
      module.render(VisFrame.silent(), larger);
      expect(_rgbAt(larger, 100, 100), 0xffffff);
    });
  });

  group("select and repeat", () {
    test("select takes the choice at its index, held to the ends", () {
      expect(_number("select(1.9, 10, 20, 30)"), 20);
      expect(_number("select(-4, 10, 20, 30)"), 10);
      expect(_number("select(99, 10, 20, 30)"), 30);
    });

    test("only the dearest choice of if and select is counted", () {
      int operations(String expression) => Preset.parse(
        _preset("[frame]\na = $expression\n$_minimalShape"),
      ).operations;
      // The condition, the dearest choice, the call and the assignment.
      expect(operations("if(time, time + time, time)"), 1 + 3 + 1 + 1);
      expect(operations("select(time, time, time + time, time)"), 6);
    });

    test("a repeat runs its lines in turn, counting from 0", () {
      final preset = Preset.parse(
        _preset(
          "[frame]\ntotal = 0\nrepeat 4 as k\ntotal = total * 10 + k\n"
          "end\ntotal += 0\n$_minimalShape",
        ),
      );
      preset.frame!.run(preset.memory);
      expect(preset.memory.values[preset.frame!.statements.last.slot], 123);
    });

    test("a repeat is counted as often as it runs", () {
      final error = _errorOf(
        _preset(
          "[shape s]\npoints: 4096\nrepeat 64 as k\n"
          "x = i + i + i + i\nend\n",
        ),
      );
      expect(error.message, contains("over the limit"));
    });

    for (final (body, message) in [
      ("repeat 0 as k\nend\n", "1 to 64"),
      ("repeat 65 as k\nend\n", "1 to 64"),
      ("repeat time as k\nend\n", "like this"),
      ("repeat 2 as k\nrepeat 2 as j\nend\nend\n", "hold another"),
      ("repeat 2 as k\na = 1\n", 'no "end"'),
      ("end\n", 'Unexpected "end"'),
      ("repeat 2 as k\nk = 1\nend\n", "read-only"),
      ("repeat 2 as k\nend\na = k\n", 'Nothing is called "k"'),
    ]) {
      test("refuses $body", () {
        expect(
          _errorOf(_preset("[frame]\n$body$_minimalShape")).message,
          contains(message),
        );
      });
    }
  });

  group("kept values, trails, dim, palette and title", () {
    test("a kept variable carries each point's own value over", () {
      // Two dots; each rises by its own step every frame.
      final source = _preset(
        "[shape s]\npoints: 2\ndraw: dots\nkeep: height\n"
        "height += 0.099 * (n + 1)\nx = n - 0.5\ny = height\n",
      );
      final surface = _run(source, frames: 3);
      expect(_rgbAt(surface, 25, 35), 0xffffff);
      expect(_rgbAt(surface, 75, 20), 0xffffff);
      expect(_lit(surface), 2);
    });

    test("kept values start again when the preset does", () {
      final plugin = PresetVisPlugin.parse(
        "p",
        _preset(
          "[shape s]\npoints: 1\ndraw: dots\nkeep: a\na += 0.1\ny = a\n",
        ),
      );
      final module = plugin.modules.single;
      for (var start = 0; start < 2; start++) {
        module.init(_Context());
        final surface = VisSurface(100, 100);
        module.render(VisFrame.silent(), surface);
        expect(_rgbAt(surface, 50, 45), 0xffffff);
        module.quit();
      }
    });

    test("a shape without a trail isn't in the next frame", () {
      final source = _preset(
        "[frame]\nfade = 1\n[shape s]\npoints: 1\ndraw: dots\n"
        "trail: off\nx = frame * 0.1\n",
      );
      expect(_lit(_run(source, frames: 4)), 1);
      expect(_lit(_run(source.replaceFirst("trail: off\n", ""), frames: 4)), 4);
    });

    test("dim takes steps off, in whole ones over time", () {
      int red(String dim, int frames) =>
          _rgbAt(
            _run(_feedback("fade = 1\ndim = $dim"), frames: frames),
            50,
            50,
          ) >>
          16;
      expect(red("2 / 255", 11), inInclusiveRange(234, 236));
      // Half a step a frame.
      expect(red("0.5 / 255", 11), inInclusiveRange(249, 251));
      expect(red("0", 11), 255);
    });

    test("the palette colors the kept picture, not what goes over it", () {
      final source = _preset(
        "[palette]\ncolor = rgb(0, i, 1 - i)\n"
        "[shape under]\npoints: 1\ndraw: dots\nx = -0.5\n"
        "[shape over]\npoints: 1\ndraw: dots\ntrail: off\nx = 0.5\n"
        "color = rgb(1, 0, 0)\n",
      );
      final surface = _run(source, frames: 3);
      // Black is the first entry and white the last.
      expect(_rgbAt(surface, 0, 0), 0x0000ff);
      expect(_rgbAt(surface, 25, 50), 0x00ff00);
      expect(_rgbAt(surface, 75, 50), 0xff0000);
    });

    test("title: on asks for the track's title", () {
      VisSurface draw(String line) {
        final module =
            PresetVisPlugin.parse(
                    "p",
                    _preset("$line$_minimalShape"),
                  ).modules.single
                  as VisTitledModule
              ..titleAge = 0
              ..init(_Titled());
        final surface = VisSurface(10, 10)..title = "stale";
        module.render(VisFrame.silent(), surface);
        return surface;
      }

      expect(draw("title: on\n").title, "3. Song");
      expect(draw("").title, isNull);
    });

    /// One frame of a preset with a title playing: its surface and style.
    (VisSurface, VisTitleStyle) titled(
      String body, {
      Object? config,
      VisContext? context,
      double age = 0,
    }) {
      final plugin = PresetVisPlugin.parse("p", _preset("$body$_minimalShape"));
      if (config != null) plugin.loadConfig(config);
      final module = plugin.modules.single as VisTitledModule
        ..titleAge = age
        ..init(context ?? _Titled());
      final surface = VisSurface(200, 100);
      module.render(VisFrame.silent(), surface);
      return (surface, module.titleStyle);
    }

    test("without outputs set, the title is white near the bottom", () {
      for (final body in ["", "[frame]\nfade = 0\n"]) {
        final (_, style) = titled("title: on\n$body");
        // 0.16 of the 2 units up, from the bottom.
        expect(style.y, closeTo(0.92, 1e-12), reason: body);
        expect([style.x, style.align, style.alpha], [0.5, 0, 1], reason: body);
        expect(style.color, 0xffffff, reason: body);
      }
    });

    test("[frame] says where the title goes and how it looks", () {
      final (surface, style) = titled(
        'title: on\ncolor tint "Tint" = #ff8000\n'
        "[frame]\ntitle_x = -xmax\ntitle_y = -ymax / 2\n"
        "title_align = -1\ntitle_size = 0.1\ntitle_color = tint\n"
        "title_alpha = 0.5\n",
      );
      expect(
        style,
        const VisTitleStyle(
          x: 0,
          y: 0.75,
          align: -1,
          size: 0.05,
          color: 0xff8000,
          alpha: 0.5,
        ),
      );
      expect(surface.title, "3. Song");
    });

    test("title values can change each frame and return to their defaults", () {
      final module =
          PresetVisPlugin.parse(
                  "p",
                  _preset(
                    "[frame]\ntitle_x += 0.5\n"
                    "title_alpha = if(frame == 0, 0.25, title_alpha)\n"
                    "title_size = 0.05 + frame * 0.05\n$_minimalShape",
                  ),
                ).modules.single
                as VisTitledModule
            ..titleAge = 0
            ..init(_Titled());
      final styles = [
        for (var i = 0; i < 2; i++)
          (module..render(VisFrame.silent(), VisSurface(200, 100))).titleStyle,
      ];
      // 0.5 of the 4 units across, from the middle, both times.
      expect([for (final s in styles) s.x], [0.625, 0.625]);
      expect([for (final s in styles) s.alpha], [0.25, 1]);
      expect(styles[0].size, closeTo(0.025, 1e-12));
      expect(styles[1].size, closeTo(0.05, 1e-12));
    });

    test("title values are held to their ranges", () {
      final (_, style) = titled(
        "[frame]\ntitle_x = 100\ntitle_y = 100\ntitle_align = -9\n"
        "title_size = 5\ntitle_alpha = 7\n",
      );
      expect(style.x, 1);
      expect(style.y, 0);
      expect(style.align, -1);
      expect(style.size, Preset.maxTitleSize / 2);
      expect(style.alpha, 1);
      expect(
        titled("[frame]\ntitle_size = 0\n").$2.size,
        Preset.minTitleSize / 2,
      );
    });

    test("mistakes with the title's outputs give their line", () {
      for (final (body, line, message) in [
        ("[frame]\ntitle_color = 1\n", 4, "holds a color"),
        ('color c "C" = #000000\n[frame]\ntitle_x = c\n', 5, "number"),
        ('slider title_size "S" 0..1 = 0\n', 3, "can't be used"),
        ("[init]\ntitle_x = 1\n", 4, "can't be used"),
        ("[shape t]\npoints: 1\ntitle_y = 1\n", 5, "can't be used"),
        ("[shape t]\npoints: 1\ny = title_y\n", 5, "can't be read here"),
        ("title_color: red\n", 3, "There is no"),
      ]) {
        final error = _errorOf(_preset("$body$_minimalShape"));
        expect(error.line, line, reason: "$body: $error");
        expect(error.message, contains(message), reason: body);
      }
    });

    test("the title shows as a song starts, then is gone", () {
      for (final (age, shown, alpha) in [
        (0.0, true, 1.0),
        (1.9, true, 1.0),
        (2.25, true, 0.5),
        // The sharp line has gone; the letters in the picture still melt.
        (3.0, true, 0.0),
        (5.0, false, 0.0),
        (double.infinity, false, 0.0),
      ]) {
        final (surface, style) = titled("title: on\n", age: age);
        expect(surface.title, shown ? "3. Song" : null, reason: "$age");
        if (shown) {
          expect(style.alpha, closeTo(alpha, 1e-12), reason: "$age");
        }
      }
    });

    /// A title shaped like a square, 10 pixels a side.
    VisTitleMask square(String title) => VisTitleMask(
      title: title,
      alpha: Uint8List(100)..fillRange(0, 100, 255),
      width: 10,
      height: 10,
      margin: 2,
    );

    /// The red of the middle of that square's place, in the left half, after
    /// frames at the given ages.
    List<int> melting(
      String frameCode,
      List<double> ages, {
      String of = "3. Song",
    }) {
      var time = Duration.zero;
      final preset = Preset.parse(
        _preset(
          "title: on\n[frame]\ntitle_x = -xmax / 2\ntitle_y = 0\n"
          "$frameCode$_minimalShape"
          "visible = 0\n",
        ),
      );
      final module =
          PresetVisPlugin("p", preset, clock: () => time).modules.single
              as VisTitledModule;
      module
        ..titleMask = square(of)
        ..init(_Titled());
      final reds = <int>[];
      for (final age in ages) {
        time += const Duration(microseconds: 16667);
        final surface = VisSurface(100, 100);
        module
          ..titleAge = age
          ..render(VisFrame.silent(), surface);
        reds.add(_rgbAt(surface, 25, 50) >> 16);
      }
      return reds;
    }

    test("the letters go into the picture only once melting begins", () {
      final reds = melting("", [1, 1.9, 2.1, 3.5, 4.9, 5.1]);
      expect(reds.sublist(0, 2), [0, 0]);
      expect(reds[2], greaterThan(200));
      // Without trails they dissolve where they are.
      expect(reds[3], inExclusiveRange(40, 100));
      expect(reds[4], lessThan(5));
      expect(reds[5], 0);
    });

    test("trails keep the melted letters after the title is gone", () {
      expect(melting("fade = 1\n", [2.1, 5.1, 9]).last, greaterThan(200));
      final worn = melting("fade = 0.9\n", [2.1, 5.1, 5.1, 5.1, 5.1]);
      expect(worn.last, lessThan(worn.first));
    });

    test("a picture that keeps and moves everything isn't smeared", () {
      // It moves 2 pixels right a frame: the one copy leaves where it was.
      final reds = melting(
        "fade = 1\n[warp]\ngrid: 2x2\nsx = x - 2 * pixel\n",
        [for (var i = 0; i < 12; i++) 2.1 + i / 60],
      );
      expect(reds.first, greaterThan(200));
      expect(reds.sublist(6), everyElement(0));
    });

    test("letters of another song aren't melted", () {
      expect(melting("fade = 1\n", [2.1], of: "Another"), [0]);
    });

    test("every preset's title can be switched, apart from its controls", () {
      for (final (line, byDefault) in [("title: on\n", true), ("", false)]) {
        final plugin = PresetVisPlugin.parse(
          "p",
          _preset("$line$_minimalShape"),
        );
        final module = plugin.modules.single as VisTitledModule;
        expect(module.showTitle, byDefault);
        expect(module.settings, isEmpty);
        expect(plugin.saveConfig(), {PresetVisPlugin.titleKey: byDefault});
        module.showTitle = !byDefault;
        expect(plugin.saveConfig(), {PresetVisPlugin.titleKey: !byDefault});
        // Saved without it, or as something else: the preset's own say.
        for (final saved in [
          <String, Object>{},
          {PresetVisPlugin.titleKey: 1},
        ]) {
          module.showTitle = !byDefault;
          plugin.loadConfig(saved);
          expect(module.showTitle, byDefault, reason: "$saved");
        }
      }
      final (surface, _) = titled(
        "title: on\n",
        config: {PresetVisPlugin.titleKey: false},
      );
      expect(surface.title, isNull);
      expect(
        titled("", config: {PresetVisPlugin.titleKey: true}).$1.title,
        "3. Song",
      );
    });

    test("a preset with every control it can have still has the switch", () {
      final plugin = PresetVisPlugin.parse(
        "p",
        _preset(
          [
            for (var i = 0; i < Preset.maxControls; i++)
              'toggle title$i "Show song title" = off\n',
            _minimalShape,
          ].join(),
        ),
      );
      final module = plugin.modules.single as VisTitledModule;
      expect(module.settings, hasLength(Preset.maxControls));
      module.showTitle = true;
      final saved = plugin.saveConfig()! as Map;
      expect(saved, hasLength(Preset.maxControls + 1));
      expect(saved[PresetVisPlugin.titleKey], true);
      expect(saved["title0"], 0);
    });

    test("refuses a kept name that is already taken", () {
      for (final keep in ["x", "a, a", "shared", "1b"]) {
        expect(
          _errorOf(
            _preset(
              "[init]\nshared = 0\n[shape s]\npoints: 1\nkeep: $keep\n",
            ),
          ).message,
          contains("can't be used as a name"),
          reason: keep,
        );
      }
    });
  });

  test("each band answers to its own part of the spectrum", () {
    // A tone at [bin] times the sample rate over the window's size.
    List<int> bands(int bin) {
      final samples = Float32List.fromList([
        for (var i = 0; i < VisFrame.windowSize; i++)
          0.2 * sin(2 * pi * bin * i / VisFrame.windowSize),
      ]);
      final rgb = _rgbAt(
        _run(
          _preset(
            "[frame]\nbackground = rgb(bass * 4, mid * 40, treble * 200)\n"
            "$_minimalShape",
          ),
          audio: VisFrame.analyze(samples, samples),
        ),
        0,
        0,
      );
      return [rgb >> 16, rgb >> 8 & 0xff, rgb & 0xff];
    }

    for (final (bin, band) in [(3, 0), (40, 1), (300, 2)]) {
      final levels = bands(bin);
      expect(levels[band], greaterThan(0), reason: "bin $bin");
      for (var other = 0; other < 3; other++) {
        if (other != band) expect(levels[other], 0, reason: "bin $bin");
      }
    }
  });

  test("the audio inputs follow the sound", () {
    final source = _preset(
      "[frame]\nbackground = rgb(bass * 4, beat, bass_rel / 4)\n"
      "$_minimalShape",
    );
    expect(_rgbAt(_run(source), 0, 0), 0);
    final loud = _rgbAt(_run(source, audio: _tone()), 0, 0);
    expect(loud >> 16, greaterThan(0));
    expect(loud >> 8 & 0xff, 255);
  });

  group("bundled presets", () {
    final files = Directory(_presets).listSync().whereType<File>().toList();

    test("there are some", () => expect(files, isNotEmpty));

    for (final file in files) {
      final name = file.uri.pathSegments.last;
      test("$name loads and draws with each option, wide and tall", () {
        final source = file.readAsStringSync();
        final preset = Preset.parse(source);
        final configs = <Map<String, int>>[
          // As it comes.
          {},
          for (final control in preset.controls)
            for (final value in switch (control.kind) {
              PresetControlKind.slider => {
                control.min,
                control.initial,
                control.max,
              },
              PresetControlKind.toggle => {0, 1},
              PresetControlKind.choice => {
                for (var i = 0; i < control.options.length; i++) i,
              },
              // A color's smallest value is black, which may draw nothing.
              PresetControlKind.color => {control.initial, control.max},
            })
              {control.id: value},
        ];
        for (final config in configs) {
          for (final (width, height) in [(160, 90), (90, 160)]) {
            final surface = _run(
              source,
              width: width,
              height: height,
              frames: 20,
              audio: _tone(),
              config: config,
            );
            expect(
              surface.pixels.toSet().length,
              greaterThan(1),
              reason: "$config at ${width}x$height",
            );
          }
        }
      });

      test("$name draws in silence and at the smallest size", () {
        final source = file.readAsStringSync();
        for (final (width, height) in [(2, 2), (160, 90)]) {
          expect(
            () => _run(source, width: width, height: height, frames: 5),
            returnsNormally,
          );
        }
      });
    }
  });

  test("Shapeshifter goes on drawing through many changes of scene", () {
    final source = File("$_presets/shapeshifter.ampvis").readAsStringSync();
    // Scenes of 6 s, so a minute and a half goes through many of both kinds.
    final surface = _run(
      source,
      width: 64,
      height: 36,
      frames: 90 * 60,
      audio: _tone(),
      config: {"hold": 6},
    );
    expect(surface.pixels.toSet().length, greaterThan(1));
  });

  group("Odyssey", () {
    // The sheet alone, and as the frame's last value the style it rests in:
    // 0 to 2 for an object, 3 to 5 for a space, -1 on the way.
    final file = File("$_presets/odyssey.ampvis").readAsStringSync();
    final source = file
        .substring(0, file.indexOf("[shape halo]"))
        .replaceFirst(
          "title_color = hot\n",
          "title_color = hot\n"
              "style = if(moved == 0, object, if(moved == 1, 3 + space, -1))\n",
        );

    for (final strand in [0, 11, 22]) {
      test("shows every style, and strand $strand never jumps", () {
        var time = Duration.zero;
        // Just one point of the strand, whose place can then be read.
        final preset = Preset.parse(
          source
              .replaceFirst("points: 2208", "points: 1")
              .replaceFirst("u = floor(n / 96) / 22", "u = $strand / 22")
              .replaceFirst("v = n % 96 / 95", "v = 0.3"),
          random: Random(1),
        );
        final module = PresetVisPlugin("p", preset, clock: () => time)
          ..loadConfig({"hold": 6});
        module.modules.single.init(_Context());
        final surface = VisSurface(64, 36);
        final audio = _tone();
        final values = preset.memory.values;
        final style = preset.frame!.statements.last.slot;

        final seen = <num>{};
        (double, double, double)? before;
        for (var frame = 0; frame < 150 * 60; frame++) {
          module.modules.single.render(audio, surface);
          time += const Duration(microseconds: 16667);
          seen.add(values[style]);
          final now = (
            values[PresetSlots.of("x")],
            values[PresetSlots.of("y")],
            values[PresetSlots.of("alpha")],
          );
          if (before case (final x, final y, final alpha)?) {
            final jump = sqrt(pow(now.$1 - x, 2) + pow(now.$2 - y, 2));
            // What jumps far has to be all but unseen on both sides of it.
            expect(
              jump < 0.3 || min(alpha, now.$3) < 0.1,
              isTrue,
              reason: "frame $frame: $jump at $alpha, then ${now.$3}",
            );
          }
          before = now;
        }
        expect(seen, {-1, 0, 1, 2, 3, 4, 5});
      });
    }
  });

  test("the MilkDrop port's neutral warp leaves the picture still", () {
    // With no zoom, turn or warp, and nothing drifting, its warp must be
    // the identity, whatever the picture's shape.
    final source = File(
      "$_presets/milkdrop.ampvis",
    ).readAsStringSync();
    final preset = Preset.parse(source);
    for (final (width, height) in [(160, 90), (90, 160)]) {
      var time = Duration.zero;
      final module = PresetVisPlugin("p", preset, clock: () => time)
        ..loadConfig({"zoom_by": 0, "rot_by": 0, "warp_by": 0, "drift": 0});
      module.modules.single.init(_Context());
      module.modules.single.render(
        VisFrame.silent(),
        VisSurface(width, height),
      );
      final warp = preset.warp!;
      final values = preset.memory.values;
      final xmax = width / min(width, height),
          ymax = height / min(width, height);
      // The slots hold the last corner computed: the bottom right. The
      // port's warp ends by setting sx, then sy.
      final statements = warp.block.statements;
      final sx = values[statements[statements.length - 2].slot];
      final sy = values[statements.last.slot];
      expect(sx, closeTo(xmax, 1e-9));
      expect(sy, closeTo(-ymax, 1e-9));
      time += const Duration(milliseconds: 16);
    }
    expect(source, contains("Copyright 2005-2013 Nullsoft"));
  });
}

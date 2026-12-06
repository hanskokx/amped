import 'dart:async';
import 'dart:math' as math;

import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart' hide Element;
import 'package:universal_web/js_interop.dart';
import 'package:universal_web/web.dart' hide Animation;

/// A picture of a skin, with a canvas animated over it in pure Dart.
///
/// Without hydration the plain picture stays. Needs `universal_web` in
/// pubspec.yaml. Must be a client component, because it touches the DOM.
@client
class Player extends StatefulComponent {
  const Player(
    this.name,
    this.description, {
    required this.width,
    required this.height,
    required this.skinWidth,
    super.key,
  });

  final String name;
  final String description;

  final int width;
  final int height;
  final int skinWidth;

  @override
  State<Player> createState() => _PlayerState();

  // --- Styles --------------------------------------------------------------

  /// Everything the player needs to look right. Where it sits (width limits,
  /// grid placement) is up to the page, e.g. `.hero .stage { max-width: 400px }`.
  @css
  static List<StyleRule> get styles => [
    css('.stage').styles(
      width: 100.percent,
      justifySelf: JustifySelf.center,
    ),
    // The perspective lives in the transform itself, so the tilt can be
    // typed and driven straight from state.
    css('.tilt').styles(
      transition: Transition(
        'transform',
        duration: Duration(milliseconds: 250),
        curve: Curve.easeOut,
      ),
    ),
    css('.player').styles(
      position: Position.relative(),
      filter: Filter.dropShadow(
        offsetX: Unit.zero,
        offsetY: 30.px,
        spread: 45.px,
        color: Color.rgba(0, 0, 0, 0.6),
      ),
      animation: Animation(
        name: 'player-float',
        duration: Duration(seconds: 7),
        curve: Curve.easeInOut,
        count: double.infinity,
      ),
      lineHeight: Unit.zero,
    ),
    css('.player img, .player canvas').styles(
      width: 100.percent,
      height: Unit.auto,
      // No typed `image-rendering` in Styles.
      raw: {'image-rendering': 'pixelated'},
    ),
    css('.player canvas').styles(
      position: Position.absolute(
        top: Unit.zero,
        left: Unit.zero,
        right: Unit.zero,
        bottom: Unit.zero,
      ),
      height: 100.percent,
    ),
    StyleRule.keyframes(
      name: 'player-float',
      styles: {
        '50%': Styles(transform: Transform.translate(y: (-12).px)),
      },
    ),
    css('@media (prefers-reduced-motion: reduce)', [
      css('.player').styles(animation: Animation.none),
    ]),
  ];
}

class _PlayerState extends State<Player> {
  String get _id => 'player-canvas-${component.name}';

  bool _still = false;
  double _tiltX = 0;
  double _tiltY = 0;
  Timer? _rest;

  IntersectionObserver? _observer;
  bool _visible = false;
  bool _running = false;
  bool _disposed = false;
  double _last = 0;
  void Function(CanvasRenderingContext2D, double)? _draw;
  CanvasRenderingContext2D? _ctx;
  HTMLCanvasElement? _canvas;
  late final JSFunction _frameJs = _frame.toJS;

  @override
  void initState() {
    super.initState();
    if (!kIsWeb) return;
    _still = window.matchMedia('(prefers-reduced-motion: reduce)').matches;
    unawaited(_start());
  }

  Timer? _watch;
  // Identifies this instance. A hot restart leaves the previous instance
  late final String _token = '${DateTime.now().microsecondsSinceEpoch}-$hashCode';

  @override
  void dispose() {
    _retire();
    super.dispose();
  }

  void _retire() {
    _disposed = true;
    _rest?.cancel();
    _watch?.cancel();
    _observer?.disconnect();
  }

  // --- Running the skin ----------------------------------------------------

  Future<void> _nextFrame() {
    final done = Completer<void>();
    window.requestAnimationFrame(((double _) => done.complete()).toJS);
    return done.future;
  }

  Future<void> _start() async {
    // Hydration may not have settled yet, so keep looking for a few frames.
    HTMLCanvasElement? canvas;
    for (var i = 0; i < 60 && canvas == null; i++) {
      await _nextFrame();
      if (_disposed) return;
      canvas = document.getElementById(_id) as HTMLCanvasElement?;
    }
    final loader = _skins[component.name];
    if (canvas == null || loader == null) {
      console.error('Player "${component.name}": canvas or skin not found'.toJS);
      return;
    }

    try {
      _draw = await loader();
    } catch (e) {
      console.error('Player "${component.name}": $e'.toJS);
      return; // The picture underneath stays.
    }
    if (_disposed) return;

    _attach(document.getElementById(_id) as HTMLCanvasElement? ?? canvas);
    _watch = Timer.periodic(const Duration(milliseconds: 500), (_) => _check());
  }

  /// Points the drawing at [canvas], replacing whatever it drew to before.
  void _attach(HTMLCanvasElement canvas) {
    _observer?.disconnect();
    _canvas = canvas;
    _ctx = canvas.getContext('2d') as CanvasRenderingContext2D;
    canvas.setAttribute('data-owner', _token);

    if (_still) {
      _render(1.3);
      return;
    }

    // Only draws while it can be seen.
    _observer = IntersectionObserver(
      ((JSArray<IntersectionObserverEntry> entries, IntersectionObserver _) {
        _visible = entries.toDart.last.isIntersecting;
        if (_visible && !_running) {
          _running = true;
          window.requestAnimationFrame(_frameJs);
        }
      }).toJS,
    )..observe(canvas);
  }

  /// Catches the canvas being replaced (hydration, hot restart) and instances
  /// that a newer one has taken over from.
  void _check() {
    if (_disposed) return;
    final current = document.getElementById(_id);
    if (current == null || !current.isConnected) return;

    final owner = current.getAttribute('data-owner');
    if (owner != null && owner != _token) {
      _retire(); // A newer instance has claimed this canvas.
      return;
    }
    if (!identical(current, _canvas)) {
      _attach(current as HTMLCanvasElement);
    }
  }

  void _render(double t) {
    final ctx = _ctx!;
    final canvas = _canvas!;
    final scale = canvas.width / component.skinWidth;
    ctx.setTransform(1.toJS, 0, 0, 1, 0, 0);
    ctx.clearRect(0, 0, canvas.width, canvas.height);
    ctx.setTransform(scale.toJS, 0, 0, scale, 0, 0);
    ctx.imageSmoothingEnabled = false;
    _draw!(ctx, t);
  }

  /// About 30 frames a second.
  void _frame(double ms) {
    if (_disposed || !_visible) {
      _running = false;
      return;
    }
    if (ms - _last >= 32) {
      _last = ms;
      _render(ms / 1000);
    }
    window.requestAnimationFrame(_frameJs);
  }

  // --- Tilt toward the pointer, or the finger touching it ------------------

  void _lean(Event event) {
    if (_still) return;
    final pointer = _Pointer(event);
    _rest?.cancel();
    final box = (event.currentTarget as Element).getBoundingClientRect();
    final x = (pointer.clientX - box.left) / box.width - 0.5;
    final y = (pointer.clientY - box.top) / box.height - 0.5;
    setState(() {
      _tiltX = -y * 7;
      _tiltY = x * 9;
    });
  }

  void _release(Event event) {
    if (_still) return;
    final touch = (event as PointerEvent).pointerType == 'touch';
    // A finger leaves as soon as it lifts, so a tap holds the lean a moment.
    _rest = Timer(Duration(milliseconds: touch ? 450 : 0), () {
      if (_disposed) return;
      setState(() {
        _tiltX = 0;
        _tiltY = 0;
      });
    });
  }

  @override
  Component build(BuildContext context) {
    return div(
      classes: 'stage',
      attributes: {'data-tilt': ''},
      events: {
        'pointermove': _lean,
        'pointerdown': _lean,
        'pointerleave': _release,
      },
      [
        div(
          classes: 'tilt',
          styles: Styles(
            transform: Transform.combine([
              Transform.perspective(1200.px),
              Transform.rotateAxis(x: _tiltX.deg, y: _tiltY.deg),
            ]),
          ),
          [
            div(classes: 'player', [
              img(
                src: 'images/${component.name}.png',
                alt: component.description,
                width: component.width,
                height: component.height,
              ),
              Component.element(
                tag: 'canvas',
                id: _id,
                attributes: {
                  'width': '${component.width}',
                  'height': '${component.height}',
                  'data-player': component.name,
                  'data-skin-width': '${component.skinWidth}',
                  'aria-hidden': 'true',
                },
              ),
            ]),
          ],
        ),
      ],
    );
  }
}

/// Pointer coordinates are fractional, but `PointerEvent.clientX` is typed
/// `int` in the generated bindings and throws on a fractional value. This view
/// of the same event declares them as the doubles they are.
extension type _Pointer(JSObject _) implements JSObject {
  external double get clientX;
  external double get clientY;
}

// --- Songs and spectrum ----------------------------------------------------

typedef _Draw = void Function(CanvasRenderingContext2D ctx, double t);

/// The same made-up songs the skin renderer puts in its pictures.
const _tracks = <(String, int)>[
  ('Neon Harbor - Midnight Static', 222),
  ('The Paper Satellites - Glass Orchard', 245),
  ('Velvet Arcade - Lo-Fi Sunrise', 178),
  ('Marlow and the Echoes - Paper Planes', 211),
  ('Juniper Static - Golden Hour', 257),
  ('Cassette Dreams - Slow Motion', 189),
  ('Orbit Garden - Night Bloom', 302),
];

/// How long each one "plays" before the next.
const _trackSeconds = 14;

String _clock(int s) => '${s ~/ 60}:${(s % 60).toString().padLeft(2, '0')}';

({int index, String title, int length, int position}) _song(double t) {
  final index = (t / _trackSeconds).floor() % _tracks.length;
  final (title, length) = _tracks[index];
  // Starts part of the way in, so the seek bar has somewhere to be.
  final position = (37 + (t % _trackSeconds)).floor();
  return (index: index, title: title, length: length, position: position);
}

/// A spectrum that moves like music: a beat in the low bands, slower swells
/// above it, and bars that fall rather than vanish.
class _Spectrum {
  _Spectrum(this.count) : levels = List.filled(count, 0), peaks = List.filled(count, 0);

  final int count;
  final List<double> levels;
  final List<double> peaks;
  double _last = 0;

  void update(double t) {
    final dt = (t - _last).clamp(0.0, 0.1);
    _last = t;
    final beat = math.pow(1 - ((t * 2.05) % 1), 3).toDouble();
    for (var i = 0; i < count; i++) {
      final x = i / count;
      final swell = 0.5 + 0.5 * math.sin(t * (2.3 + x * 5) + i * 1.7);
      final flutter = 0.5 + 0.5 * math.sin(t * (11 + (i % 5) * 2.9) + i * 4.2);
      final target = math.min(
        1.0,
        (1 - x) * beat * 0.75 + swell * 0.4 + flutter * 0.28 * (1 - x * 0.5),
      );
      levels[i] = math.max(target, levels[i] - dt * 2.2);
      peaks[i] = math.max(levels[i], peaks[i] - dt * 0.55);
    }
  }
}

Future<HTMLImageElement> _load(String src) {
  final done = Completer<HTMLImageElement>();
  final image = HTMLImageElement();
  image.onLoad.first.then((_) => done.complete(image));
  image.onError.first.then((_) => done.completeError('Could not load $src'));
  image.src = src;
  return done.future;
}

void _fill(CanvasRenderingContext2D ctx, String color) => ctx.fillStyle = color.toJS;

// --- The classic skin ------------------------------------------------------

final _skins = <String, Future<_Draw> Function()>{'classic': _classic};

/// viscolor.txt, from the top of the analyzer to the bottom.
const _visColors = [
  '#ef3110',
  '#ce2910',
  '#d65a00',
  '#d66600',
  '#d67300',
  '#c67b08',
  '#dea518',
  '#d6b521',
  '#bdde29',
  '#94de21',
  '#29ce10',
  '#32be10',
  '#39b510',
  '#319c08',
  '#299400',
  '#188408',
];

/// Where each character is in text.bmp: 5x6 cells.
const _fontRows = [
  'ABCDEFGHIJKLMNOPQRSTUVWXYZ"@',
  "0123456789….:()-'!_+\\/[]^&%,=\$#",
];

Future<_Draw> _classic() async {
  final [numbers, text, posbar, playpaus] = await Future.wait(
    ['numbers', 'text', 'posbar', 'playpaus'].map((n) => _load('images/skins/$n.png')),
  );
  final bars = _Spectrum(19);

  void write(
    CanvasRenderingContext2D ctx,
    String string,
    double x,
    double y,
  ) {
    for (final rune in string.toUpperCase().runes) {
      final c = String.fromCharCode(rune);
      var row = 0;
      var column = _fontRows[0].indexOf(c);
      if (column < 0) {
        row = 1;
        column = _fontRows[1].indexOf(c);
      }
      if (column < 0) {
        row = 0;
        column = 30; // A space.
      }
      ctx.drawImage(text, column * 5, row * 6, 5, 6, x, y, 5, 6);
      x += 5;
    }
  }

  return (CanvasRenderingContext2D ctx, double t) {
    final now = _song(t);

    // The play indicator, over the picture's "stopped" one.
    _fill(ctx, '#000');
    ctx.fillRect(26, 28, 9, 9);
    ctx.drawImage(playpaus, 0, 0, 9, 9, 26, 28, 9, 9);

    // The time.
    final minutes = now.position ~/ 60;
    final seconds = now.position % 60;
    for (final (x, digit) in [
      (48, 0),
      (60, minutes),
      (78, seconds ~/ 10),
      (90, seconds % 10),
    ]) {
      ctx.drawImage(numbers, digit * 9, 0, 9, 13, x, 26, 9, 13);
    }

    // The analyzer: 19 bars of 3 pixels, 16 rows high.
    bars.update(t);
    for (var i = 0; i < 19; i++) {
      final height = (bars.levels[i] * 16).round();
      for (var row = 16 - height; row < 16; row++) {
        _fill(ctx, _visColors[row]);
        ctx.fillRect(24 + i * 4, 43 + row, 3, 1);
      }
      final peak = (bars.peaks[i] * 15).round();
      _fill(ctx, '#969696');
      ctx.fillRect(24 + i * 4, 58 - peak, 3, 1);
    }

    // The title, scrolling five characters a second.
    final line = '${now.index + 1}. ${now.title} (${_clock(now.length)})  ***  ';
    final from = ((t % _trackSeconds) * 5).floor() % line.length;
    write(ctx, (line + line).substring(from, from + 30), 112, 27);
    write(ctx, '320', 111, 43);
    write(ctx, '44', 156, 43);

    // The seek bar.
    ctx.drawImage(posbar, 0, 0, 248, 10, 16, 72, 248, 10);
    final along = (now.position / now.length * (248 - 29)).round();
    ctx.drawImage(posbar, 248, 0, 29, 10, 16 + along, 72, 29, 10);

    // The playlist, 232 pixels down, in pledit.txt's colors.
    ctx.font = '9px Arial, Helvetica, sans-serif';
    ctx.textBaseline = 'middle';
    for (final (i, (title, length)) in _tracks.indexed) {
      final y = 254 + i * 13;
      final current = i == now.index;
      _fill(ctx, current ? '#0000c6' : '#000');
      ctx.fillRect(12, y, 243, 13);
      _fill(ctx, current ? '#fff' : '#0f0');
      ctx.textAlign = 'left';
      ctx.fillText('${i + 1}. $title', 14, y + 7);
      ctx.textAlign = 'right';
      ctx.fillText(_clock(length), 253, y + 7);
    }
    write(ctx, '${_clock(now.position)}/26:44', 133, 436);
  };
}

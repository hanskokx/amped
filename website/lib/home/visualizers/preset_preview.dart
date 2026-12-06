import 'dart:async';

import 'package:amped_website/common/styles/colors.dart';
import 'package:amped_website/common/styles/linear_gradient.dart';
import 'package:amped_website/home/visualizers/preset_preview_stub.dart'
    if (dart.library.js_interop) 'package:amped_website/home/visualizers/preset_preview_web.dart'
    as impl;
import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';
import 'package:universal_web/web.dart' show HTMLCanvasElement, window;

/// A visualizer preset running, drawn by the same engine as the studio's
/// preview and the app, to the studio's demo sound.
///
/// It starts when it scrolls into view and rests when it scrolls away.
/// Pointed at, it dims and offers a button that pauses it; a tap does the
/// same on a touch screen. It is a client component because it draws to a
/// canvas.
@client
class PresetPreview extends StatefulComponent {
  const PresetPreview({required this.source, required this.name, super.key});

  /// The preset's text.
  final String source;

  /// The preset's name, for those who can't see it.
  final String name;

  @override
  State<PresetPreview> createState() => _PresetPreviewState();

  static const Duration _fade = Duration(milliseconds: 250);

  @css
  static List<StyleRule> get styles => [
    css('.preset-stage').styles(
      display: Display.block,
      position: Position.relative(),
      width: 100.percent,
      aspectRatio: AspectRatio(16, 9),
      border: Border.all(style: BorderStyle.solid, color: AppColors.line, width: 1.px),
      radius: BorderRadius.circular(16.px),
      overflow: Overflow.hidden,
      shadow: BoxShadow(
        offsetX: Unit.zero,
        offsetY: 30.px,
        blur: 60.px,
        color: Color.rgba(0, 0, 0, 0.45),
      ),
      backgroundColor: Color.rgba(9, 7, 16, 1),
    ),
    css('.preset-canvas').styles(
      display: Display.block,
      position: Position.absolute(top: Unit.zero, left: Unit.zero),
      width: 100.percent,
      height: 100.percent,
    ),

    // The cover over the picture: all of it is the button, so a tap anywhere
    // pauses.
    css('.preset-overlay').styles(
      display: Display.flex,
      position: Position.absolute(top: Unit.zero, right: Unit.zero, bottom: Unit.zero, left: Unit.zero),
      padding: Spacing.zero,
      border: Border.none,
      opacity: 0,
      backdropFilter: Filter.blur(8.px),
      cursor: Cursor.pointer,
      transition: Transition('opacity', duration: _fade, curve: Curve.ease),
      justifyContent: JustifyContent.center,
      alignItems: AlignItems.center,
      backgroundColor: AppColors.background.withOpacity(0.45),
    ),
    // Shown while pointed at or focused, and for as long as it is paused.
    css(
      '.preset-stage:hover .preset-overlay, '
      '.preset-overlay:focus-visible, '
      '.preset-overlay[aria-pressed="true"]',
    ).styles(opacity: 1),

    // The round button, colored like the equalizer bars.
    css('.preset-button').styles(
      display: Display.flex,
      width: 76.px,
      height: 76.px,
      radius: BorderRadius.circular(50.percent),
      shadow: BoxShadow(
        offsetX: Unit.zero,
        offsetY: 10.px,
        blur: 36.px,
        color: Color.rgba(139, 77, 255, 0.55),
      ),
      transition: Transition('transform', duration: _fade, curve: Curve.ease),
      justifyContent: JustifyContent.center,
      alignItems: AlignItems.center,
      gap: Gap.all(7.px),
      backgroundImage: LinearGradientStyle(angle: 135.deg, stops: [AppColors.hot, AppColors.accent]),
    ),
    css('.preset-overlay:hover .preset-button, .preset-overlay:focus-visible .preset-button').styles(
      transform: Transform.scale(1.08),
    ),
    // Pause is two bars...
    css('.preset-button i').styles(
      width: 7.px,
      height: 26.px,
      radius: BorderRadius.circular(3.px),
      backgroundColor: Colors.white,
    ),
    // ...and play is a triangle cut from one.
    css('.preset-overlay[aria-pressed="true"] .preset-button i:first-child').styles(
      width: 24.px,
      height: 28.px,
      margin: Margin.only(left: 5.px),
      radius: BorderRadius.circular(Unit.zero),
      raw: {'clip-path': 'polygon(0 0, 100% 50%, 0 100%)'},
    ),
    css('.preset-overlay[aria-pressed="true"] .preset-button i:last-child').styles(display: Display.none),
  ];
}

class _PresetPreviewState extends State<PresetPreview> {
  final _canvasKey = GlobalNodeKey<HTMLCanvasElement>();
  impl.PreviewControl? _control;
  Timer? _retry;
  Timer? _watch;
  HTMLCanvasElement? _attachedTo;
  bool _paused = false;

  /// Whether visitors asked for less motion: the picture is one frame, and
  /// there is nothing to pause.
  bool _still = false;

  @override
  void initState() {
    super.initState();
    if (!kIsWeb) return;
    _still = window.matchMedia('(prefers-reduced-motion: reduce)').matches;
    context.binding.addPostFrameCallback(_start);
    // In development, Jaspr can swap in freshly rendered HTML and reload the
    // components onto it, which replaces the canvas that was being drawn to.
    // This notices, and starts over on the new one.
    _watch = Timer.periodic(const Duration(milliseconds: 500), (_) => _check());
  }

  @override
  void onReload() {
    super.onReload();
    _check();
  }

  void _check() {
    if (!mounted || _attachedTo == null) return;
    final current = _canvasKey.currentNode;
    if (current != null && !identical(current, _attachedTo)) {
      _control?.stop();
      _control = null;
      _attachedTo = null;
      _start();
    }
  }

  void _start([int attempt = 0]) {
    if (!mounted) return;
    final canvas = _canvasKey.currentNode;
    if (canvas == null) {
      // Hydration may not have settled yet.
      if (attempt < 20) _retry = Timer(const Duration(milliseconds: 50), () => _start(attempt + 1));
      return;
    }
    _attachedTo = canvas;
    _control = impl.runPreview(canvas, component.source, still: _still);
    if (_paused) _control?.pause(true);
  }

  void _toggle() {
    setState(() => _paused = !_paused);
    _control?.pause(_paused);
  }

  @override
  void dispose() {
    _retry?.cancel();
    _watch?.cancel();
    _control?.stop();
    super.dispose();
  }

  @override
  Component build(BuildContext context) {
    return div(classes: 'preset-stage', [
      Component.element(
        tag: 'canvas',
        key: _canvasKey,
        classes: 'preset-canvas',
        attributes: {
          'role': 'img',
          'aria-label': _still
              ? 'A frame of the ${component.name} visualizer'
              : 'The ${component.name} visualizer running',
        },
      ),
      if (!_still)
        button(
          classes: 'preset-overlay',
          type: ButtonType.button,
          attributes: {'aria-pressed': '$_paused', 'aria-label': 'Pause the visualizer'},
          onClick: _toggle,
          [
            span(classes: 'preset-button', attributes: {'aria-hidden': 'true'}, [i([]), i([])]),
          ],
        ),
    ]);
  }
}

import "dart:async";
import "dart:math";

import "package:amped_classic_skin/amped_classic_skin.dart";
import "package:amped_core/amped_core.dart";
import "package:amped_l10n/amped_l10n.dart";
import "package:amped_platform_ui/amped_platform_ui.dart";
import "package:amped_storage/amped_storage.dart";
import "package:flutter/foundation.dart" show listEquals, visibleForTesting;
import "package:flutter/rendering.dart" show OrdinalSortKey;
import "package:material_ui/material_ui.dart";

/// The saved settings of the menu guide's earlier releases.
class MobileMenuGuideMigrations implements SettingsMigrations {
  const MobileMenuGuideMigrations();

  @override
  String get id => "mobile_menu_guide";

  @override
  List<SettingsMigration> get migrations => const [
    SettingsMigration(
      version: 1,
      name: "carry the first guide's progress over to the seen steps",
      run: carryOverFirstGuide,
    ),
  ];

  /// The first guide saved how far it got, or that it was done; the steps
  /// are saved one by one now. Adds the steps that stood for that progress to
  /// the seen ones and forgets the two old keys.
  static Future<void> carryOverFirstGuide(KeyValueStore store) async {
    final legacySeen = store.getBool(MobileMenuGuide.legacySeenKey);
    final legacyStep = store.getInt(MobileMenuGuide.legacyStepKey);
    if (legacySeen == null && legacyStep == null) return;
    const legacy = MobileMenuGuide._legacySteps;
    final seen = {
      ...?store.getStringList(MobileMenuGuide.seenStepsKey),
      ...(legacySeen ?? false)
          ? legacy
          : legacy.take((legacyStep ?? 0).clamp(0, legacy.length)),
    };
    await store.setStringList(MobileMenuGuide.seenStepsKey, seen.toList());
    await store.remove(MobileMenuGuide.legacySeenKey);
    await store.remove(MobileMenuGuide.legacyStepKey);
  }
}

/// The places in the player the first-run guide points at, besides the menu
/// button (see [ClassicMenuButtonAnchor]). The player puts each key on what
/// takes the finger there, while that is on the screen.
class MobileGuideAnchors extends InheritedWidget {
  const MobileGuideAnchors({
    required this.mainTitle,
    required this.playlistTitle,
    required this.playlistCorner,
    required this.visCorner,
    required super.child,
    super.key,
  });

  /// Where a title bar is touched and held, or double-tapped.
  final GlobalKey mainTitle, playlistTitle;

  /// The bottom-right corners with a resize grip: the playlist's, which a
  /// closed or shaded one doesn't have, and the visualizer's.
  final GlobalKey playlistCorner, visCorner;

  static MobileGuideAnchors? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<MobileGuideAnchors>();

  @override
  bool updateShouldNotify(MobileGuideAnchors oldWidget) =>
      oldWidget.mainTitle != mainTitle ||
      oldWidget.playlistTitle != playlistTitle ||
      oldWidget.playlistCorner != playlistCorner ||
      oldWidget.visCorner != visCorner;
}

/// The steps of the guide. They are shown in the order they are listed, and
/// the list may be rearranged freely: what is saved is each step's [id], a
/// UUID that stays with the step wherever it moves. Never change or reuse an
/// id. Give a new step a new one (`uuidgen`) and put it where it belongs; a
/// user who has seen the others is shown only that step.
enum _Step {
  menu("f31621a2-22f3-4edf-a40e-4ed303ab5c22"),
  arrange("ca2e2d2c-334a-4d9a-8635-3a8e7ef81b0c"),
  resize("75b3bfcc-3c8f-43b9-9f20-c0fb46a08778"),
  shade("41490323-cc85-4f98-b435-89314696f179"),
  speed("0b0c1e56-8f0e-4b0e-9c61-5a9d5f0f6a52");

  const _Step(this.id);

  final String id;
}

/// What a step points at: where on the screen, and whether it is a corner a
/// window is resized by.
@immutable
class _Spot {
  const _Spot(this.rect, {this.corner = false});

  final Rect rect;
  final bool corner;

  @override
  bool operator ==(Object other) =>
      other is _Spot && other.rect == rect && other.corner == corner;

  @override
  int get hashCode => Object.hash(rect, corner);
}

/// The first-run guide over [child], /// button and what it opens, then moving windows, resizing them, shading,
/// and the speed slider. Tapping the menu button opens the menu and goes on to the
/// next step. The guide goes for good after its last step, or when it is
/// skipped.
///
/// It shows only while its route is on top, so it waits behind dialogs,
/// sheets and pages, and only while what it points at is on the screen.
/// Wherever that moves, the guide follows.
class MobileMenuGuide extends StatefulWidget {
  const MobileMenuGuide({
    required this.onOpenMenu,
    required this.child,
    this.replay,
    super.key,
  });

  /// The ids of the steps that were seen or skipped.
  static const String seenStepsKey = "amped.mobile_menu_guide_seen_steps";

  /// Before steps were saved one by one: set once the guide was finished or
  /// skipped. [MobileMenuGuideMigrations] carries it over.
  static const String legacySeenKey = "amped.mobile_menu_guide_seen";

  /// Before steps were saved one by one: the step reached.
  static const String legacyStepKey = "amped.mobile_menu_guide_step";

  /// The steps there were when the two legacy keys were written, in their
  /// order then, which the steps' order now doesn't change.
  static const List<String> _legacySteps = [
    "f31621a2-22f3-4edf-a40e-4ed303ab5c22", // menu
    "ca2e2d2c-334a-4d9a-8635-3a8e7ef81b0c", // arrange
    "75b3bfcc-3c8f-43b9-9f20-c0fb46a08778", // resize
    "41490323-cc85-4f98-b435-89314696f179", // shade
  ];

  /// Opens the main menu, as the button under the guide would.
  final VoidCallback onOpenMenu;

  /// Shows the whole guide again, each time this notifies, whatever was seen.
  final Listenable? replay;

  /// What has the player in it.
  final Widget child;

  @override
  State<MobileMenuGuide> createState() => _MobileMenuGuideState();
}

class _MobileMenuGuideState extends State<MobileMenuGuide> {
  final GlobalKey _menuButton = GlobalKey(debugLabel: "main menu button");
  final GlobalKey _speedSlider = GlobalKey(debugLabel: "speed slider");
  final GlobalKey _mainTitle = GlobalKey(debugLabel: "main title bar");
  final GlobalKey _playlistTitle = GlobalKey(debugLabel: "playlist title");
  final GlobalKey _playlistCorner = GlobalKey(debugLabel: "playlist corner");
  final GlobalKey _visCorner = GlobalKey(debugLabel: "visualizer corner");

  /// The steps to show this time: those not yet seen, or all of them when
  /// shown again.
  List<_Step> _queue = const [];

  /// Where in [_queue] the guide is.
  int _at = 0;

  /// The ids of the steps seen or skipped, as saved.
  final Set<String> _seen = {};

  /// Whether the guide was asked for again before what was saved was read.
  bool _replayed = false;

  /// The step yet to be dismissed, or null once the guide is done.
  _Step? get _step => _at < _queue.length ? _queue[_at] : null;

  /// What the step points at while it is in sight, in this widget.
  _Spot? _spot;

  /// Whether there is no resize grip to point at.
  bool _noCorner = false;

  /// Whether there is no speed slider to point at.
  bool _noSlider = false;

  bool _watching = false;

  /// Whether the step's places were already scrolled to since one of them
  /// left the screen.
  bool _scrolledTo = false;

  @override
  void initState() {
    super.initState();
    widget.replay?.addListener(_replay);
    unawaited(_load());
  }

  @override
  void didUpdateWidget(MobileMenuGuide oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.replay == widget.replay) return;
    oldWidget.replay?.removeListener(_replay);
    widget.replay?.addListener(_replay);
  }

  @override
  void dispose() {
    widget.replay?.removeListener(_replay);
    super.dispose();
  }

  Future<void> _load() async {
    _seen.addAll(
      Injector.instance<KeyValueStore>().getStringList(
            MobileMenuGuide.seenStepsKey,
          ) ??
          [],
    );
    if (!mounted || _replayed) return;
    final pending = [
      for (final step in _Step.values)
        if (!_seen.contains(step.id)) step,
    ];
    if (pending.isNotEmpty) {
      setState(() {
        _queue = pending;
        _at = 0;
      });
    }
  }

  /// Starts the whole guide over.
  void _replay() {
    _replayed = true;
    setState(() {
      _queue = _Step.values;
      _at = 0;
      _spot = null;
      _noCorner = false;
      _noSlider = false;
      _scrolledTo = false;
    });
  }

  /// Looks for the step's places after this frame and each one that follows,
  /// as turning the screen, scrolling, moving a window or a new skin can move
  /// them. This asks for no frames of its own.
  void _watch() {
    if (_watching) return;
    _watching = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _watching = false;
      final step = _step;
      if (!mounted || step == null) return;
      final noCorner = step == _Step.resize && _corner == null;
      final noSlider =
          step == _Step.speed && _speedSlider.currentContext == null;
      final spot = _find(step);
      if (spot != _spot || noCorner != _noCorner || noSlider != _noSlider) {
        setState(() {
          _spot = spot;
          _noCorner = noCorner;
          _noSlider = noSlider;
        });
      }
      _watch();
    });
  }

  /// The grip to point at, the playlist's before the visualizer's.
  GlobalKey? get _corner => [
    _playlistCorner,
    _visCorner,
  ].where((key) => key.currentContext != null).firstOrNull;

  /// The place of [step], and whether it is a grip. The main window's title
  /// bar stands in for what isn't there.
  (GlobalKey, bool) _place(_Step step) => switch (step) {
    _Step.menu => (_menuButton, false),
    _Step.arrange when _playlistTitle.currentContext != null => (
      _playlistTitle,
      false,
    ),
    _Step.resize when _corner != null => (_corner!, true),
    _Step.speed when _speedSlider.currentContext != null => (
      _speedSlider,
      false,
    ),
    _Step.speed ||
    _Step.arrange ||
    _Step.resize ||
    _Step.shade => (_mainTitle, false),
  };

  _Spot? _find(_Step step) {
    final own = context.findRenderObject();
    if (own is! RenderBox || !own.hasSize) return null;
    final inSight = MediaQuery.paddingOf(context).deflateRect(
      Offset.zero & own.size,
    );
    final (key, corner) = _place(step);
    final place = key.currentContext;
    final box = place?.findRenderObject();
    if (place == null || box is! RenderBox || !box.attached || !box.hasSize) {
      return null;
    }
    final rect = MatrixUtils.transformRect(
      box.getTransformTo(own),
      Offset.zero & box.size,
    );
    if (inSight.contains(rect.center)) {
      _scrolledTo = false;
      return _Spot(rect, corner: corner);
    }
    if (!_scrolledTo && (ModalRoute.isCurrentOf(context) ?? true)) {
      // Scrolled away: bring it back, once.
      _scrolledTo = true;
      unawaited(Scrollable.ensureVisible(place, alignment: 0.5));
    }
    return null;
  }

  /// Saves that [steps] were seen or skipped.
  void _markSeen(Iterable<_Step> steps) {
    _seen.addAll(steps.map((step) => step.id));
    unawaited(
      Injector.instance<KeyValueStore>().setStringList(
        MobileMenuGuide.seenStepsKey,
        _seen.toList(),
      ),
    );
  }

  /// Goes to the step at [at] in the queue, or ends the guide past its end.
  void _goTo(int at) {
    setState(() {
      _at = at;
      _spot = null;
      _noCorner = false;
      _noSlider = false;
      _scrolledTo = false;
    });
  }

  void _next() {
    final step = _step;
    if (step == null) return;
    _markSeen([step]);
    _goTo(_at + 1);
  }

  /// Ends the guide, and counts every step as seen, those after this one
  /// too, until a release has a new one.
  void _skip() {
    if (_step == null) return;
    _markSeen(_Step.values);
    _goTo(_queue.length);
  }

  void _openMenu() {
    // The rest waits behind the menu and what it opens.
    _next();
    widget.onOpenMenu();
  }

  @override
  Widget build(BuildContext context) {
    final onTop = ModalRoute.isCurrentOf(context) ?? true;
    final step = _step;
    if (step != null) _watch();
    final spot = _spot;
    final showing = onTop && step != null && spot != null;
    return PopScope(
      // Back skips the guide first.
      canPop: !showing,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && showing) _skip();
      },
      child: Stack(
        fit: StackFit.expand,
        children: [
          // A screen reader gets only the guide while it is up.
          ExcludeSemantics(
            excluding: showing,
            child: ClassicMenuButtonAnchor(
              anchorKey: _menuButton,
              label: AppLocalizations.of(context).mobileMainMenuButton,
              child: ClassicSpeedSliderAnchor(
                anchorKey: _speedSlider,
                child: MobileGuideAnchors(
                  mainTitle: _mainTitle,
                  playlistTitle: _playlistTitle,
                  playlistCorner: _playlistCorner,
                  visCorner: _visCorner,
                  child: widget.child,
                ),
              ),
            ),
          ),
          if (showing)
            _Guide(
              key: ValueKey(step),
              step: step,
              queue: _queue,
              spot: spot,
              noCorner: _noCorner,
              noSlider: _noSlider,
              onOpenMenu: _openMenu,
              onNext: _next,
              onSkip: _skip,
            ),
        ],
      ),
    );
  }
}

/// The dimmed screen with the step's place marked and the words by it.
/// The color of what moves in the guide, told apart from the accent of its
/// ring and its button: the theme's second color, or the accent's opposite
/// where a tint or a skin has brought the accent close to that. Either is
/// light enough for the dark shade it is drawn on.
@visibleForTesting
Color guideMotionColor(ColorScheme colors) {
  final accent = HSLColor.fromColor(colors.primary);
  final second = HSLColor.fromColor(colors.tertiary);
  final apart = (accent.hue - second.hue).abs();
  // A gray accent is apart from any color.
  final distinct = accent.saturation < 0.15 || min(apart, 360 - apart) >= 60;
  final hsl = distinct
      ? second
      : accent.withHue((accent.hue + 180) % 360).withSaturation(0.9);
  return hsl.withLightness(max(hsl.lightness, 0.65)).toColor();
}

class _Guide extends StatelessWidget {
  static const _buttonStyle = ButtonStyle(
    minimumSize: WidgetStatePropertyAll(Size(64, 44)),
  );

  const _Guide({
    required this.step,
    required this.queue,
    required this.spot,
    required this.noCorner,
    required this.noSlider,
    required this.onOpenMenu,
    required this.onNext,
    required this.onSkip,
    super.key,
  });

  final _Step step;

  /// The steps shown this time, [step] among them.
  final List<_Step> queue;
  final _Spot spot;
  final bool noCorner, noSlider;
  final VoidCallback onOpenMenu, onNext, onSkip;

  /// The least size of what a finger has to hit.
  static const double _touchSize = 48;

  /// A round mark about the small menu button, and a box about the rest.
  RRect get _mark {
    if (step != _Step.menu) {
      return RRect.fromRectAndRadius(
        spot.rect.inflate(4),
        const Radius.circular(8),
      );
    }
    final radius = max(16.0, spot.rect.longestSide / 2 + 8);
    return RRect.fromRectAndRadius(
      Rect.fromCircle(center: spot.rect.center, radius: radius),
      Radius.circular(radius),
    );
  }

  @override
  Widget build(BuildContext context) {
    final text = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final mark = _mark;
    // Where the finger shown dragging a grip goes.
    final drag = spot.corner
        ? _DragDemo.areaFor(mark.center)
        : Rect.fromCenter(center: mark.center, width: 0, height: 0);
    final messages = switch (step) {
      _Step.menu => [text.mobileMenuGuideMessage],
      _Step.speed => [
        text.mobileMenuGuideSpeed,
        if (noSlider) text.mobileMenuGuideNoSpeed,
      ],
      _Step.arrange => [text.mobileMenuGuideMove],
      _Step.resize => [
        text.mobileMenuGuideResize,
        if (noCorner) text.mobileMenuGuideNoCorner,
      ],
      _Step.shade => [
        text.mobileMenuGuideShade,
        text.mobileMenuGuideShaded,
      ],
    };
    final last = step == queue.last;
    return Semantics(
      scopesRoute: true,
      namesRoute: true,
      explicitChildNodes: true,
      label: text.mobileMenuGuideTitle,
      onDismiss: onSkip,
      child: Stack(
        fit: StackFit.expand,
        children: [
          GestureDetector(
            key: const ValueKey("menu-guide-scrim"),
            behavior: HitTestBehavior.opaque,
            excludeFromSemantics: true,
            onTap: onSkip,
            // A drag mustn't reach what is underneath.
            onPanStart: (_) {},
            child: CustomPaint(
              painter: _SpotlightPainter([mark], theme.colorScheme.primary),
            ),
          ),
          if (step != _Step.menu)
            // Trying what is shown on the spot must not skip the guide.
            Positioned.fromRect(
              rect: mark.outerRect,
              child: GestureDetector(
                key: ValueKey(
                  spot.corner ? "menu-guide-corner" : "menu-guide-spot",
                ),
                behavior: HitTestBehavior.opaque,
                excludeFromSemantics: true,
                onTap: () {},
                onPanStart: (_) {},
              ),
            ),
          // What moves takes the theme's other color, apart from the ring and
          // the button.
          if (spot.corner)
            Positioned.fromRect(
              rect: drag,
              child: IgnorePointer(
                child: _DragDemo(color: guideMotionColor(theme.colorScheme)),
              ),
            ),
          if (step == _Step.shade)
            Positioned.fromRect(
              rect: Rect.fromCircle(
                center: mark.center,
                radius: _DoubleTapDemo.radius,
              ),
              child: IgnorePointer(
                child: _DoubleTapDemo(
                  color: guideMotionColor(theme.colorScheme),
                ),
              ),
            ),
          CustomSingleChildLayout(
            delegate: _CalloutPlacement(
              mark: spot.corner
                  ? mark.outerRect.expandToInclude(drag)
                  : mark.outerRect,
              padding: MediaQuery.paddingOf(context),
            ),
            child: PlatformMaterial(
              key: const ValueKey("menu-guide-callout"),
              color: theme.colorScheme.surfaceContainerHigh,
              elevation: 6,
              borderRadius: BorderRadius.circular(12),
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(16, 16, 8, 4),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: Semantics(
                        sortKey: const OrdinalSortKey(0),
                        // Read out as each step comes.
                        liveRegion: true,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          spacing: 8,
                          children: [
                            Text(
                              text.mobileMenuGuideStep(
                                queue.indexOf(step) + 1,
                                queue.length,
                              ),
                              style: theme.textTheme.labelMedium,
                            ),
                            for (final message in messages)
                              Text(message, style: theme.textTheme.bodyLarge),
                          ],
                        ),
                      ),
                    ),
                    // In the platform's look, and sized for a finger.
                    PlatformLookPreview(
                      child: OverflowBar(
                        alignment: MainAxisAlignment.end,
                        overflowAlignment: OverflowBarAlignment.end,
                        spacing: 12,
                        overflowSpacing: 8,
                        children: [
                          if (!last)
                            Semantics(
                              sortKey: const OrdinalSortKey(2),
                              child: PlatformOutlinedButton(
                                style: _buttonStyle,
                                onPressed: onSkip,
                                child: Text(text.mobileMenuGuideSkip),
                              ),
                            ),
                          Semantics(
                            sortKey: const OrdinalSortKey(3),
                            child: PlatformFilledButton(
                              style: _buttonStyle,
                              onPressed: onNext,
                              child: Text(
                                last
                                    ? text.mobileMenuGuideDismiss
                                    : text.mobileMenuGuideNext,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          // Above the callout, so it can always be tapped.
          if (step == _Step.menu)
            Positioned.fromRect(
              rect: Rect.fromCircle(
                center: mark.center,
                radius: max(mark.width, _touchSize) / 2,
              ),
              child: Semantics(
                container: true,
                sortKey: const OrdinalSortKey(1),
                button: true,
                label: text.mobileMainMenuButton,
                onTap: onOpenMenu,
                child: GestureDetector(
                  key: const ValueKey("menu-guide-target"),
                  behavior: HitTestBehavior.opaque,
                  excludeFromSemantics: true,
                  onTap: onOpenMenu,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// A finger tapping twice, a few times over, then resting. It stays still
/// where animations are turned off.
class _DoubleTapDemo extends StatefulWidget {
  const _DoubleTapDemo({required this.color});

  static const double radius = 36;

  final Color color;

  @override
  State<_DoubleTapDemo> createState() => _DoubleTapDemoState();
}

class _DoubleTapDemoState extends State<_DoubleTapDemo>
    with SingleTickerProviderStateMixin {
  static const int _times = 3;

  late final AnimationController _taps = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1400),
  );

  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started || MediaQuery.disableAnimationsOf(context)) return;
    _started = true;
    unawaited(_taps.repeat(count: _times));
  }

  @override
  void dispose() {
    _taps.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => CustomPaint(
    key: const ValueKey("menu-guide-double-tap"),
    painter: _DoubleTapPainter(_taps, widget.color),
  );
}

/// Two rings spreading one after the other; at rest, both drawn still.
class _DoubleTapPainter extends CustomPainter {
  _DoubleTapPainter(this.taps, this.color) : super(repaint: taps);

  final Animation<double> taps;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    void ring(double reach, double strength) => canvas.drawCircle(
      center,
      size.shortestSide / 2 * reach,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..color = color.withValues(alpha: strength),
    );
    canvas.drawCircle(center, 6, Paint()..color = color);
    if (!taps.isAnimating) {
      ring(0.45, 1);
      ring(0.75, 0.6);
      return;
    }
    for (final start in const [0.0, 0.22]) {
      final spread = (taps.value - start) / 0.35;
      if (spread < 0 || spread > 1) continue;
      ring(0.2 + 0.8 * spread, 1 - spread);
    }
  }

  @override
  bool shouldRepaint(_DoubleTapPainter oldDelegate) =>
      oldDelegate.color != color;
}

/// A finger dragging a grip up and back, a few times over, then resting. It
/// stays still where animations are turned off.
class _DragDemo extends StatefulWidget {
  const _DragDemo({required this.color});

  static const double travel = 72;
  static const double radius = 14;

  /// The room it takes, from a grip centered on [grip] upward.
  static Rect areaFor(Offset grip) => Rect.fromLTRB(
    grip.dx - radius,
    grip.dy - travel - radius,
    grip.dx + radius,
    grip.dy + radius,
  );

  final Color color;

  @override
  State<_DragDemo> createState() => _DragDemoState();
}

class _DragDemoState extends State<_DragDemo>
    with SingleTickerProviderStateMixin {
  static const int _times = 3;

  late final AnimationController _drags = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2000),
  );

  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started || MediaQuery.disableAnimationsOf(context)) return;
    _started = true;
    unawaited(_drags.repeat(count: _times));
  }

  @override
  void dispose() {
    _drags.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => CustomPaint(
    key: const ValueKey("menu-guide-drag"),
    painter: _DragPainter(_drags, widget.color),
  );
}

/// The finger, with the way it has come; at rest, an arrow up and down from
/// the grip.
class _DragPainter extends CustomPainter {
  _DragPainter(this.drags, this.color) : super(repaint: drags);

  final Animation<double> drags;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    const radius = _DragDemo.radius;
    final grip = Offset(size.width / 2, size.height - radius);
    final top = Offset(size.width / 2, radius);
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round
      ..color = color;
    final fill = Paint()..color = color;
    if (!drags.isAnimating) {
      canvas.drawLine(grip, top, line);
      for (final (end, towards) in [(top, 1.0), (grip, -1.0)]) {
        for (final side in const [-6.0, 6.0]) {
          canvas.drawLine(end, end + Offset(side, 7 * towards), line);
        }
      }
      return;
    }
    // Up, a rest, back down, a rest.
    final t = drags.value;
    final up = t < 0.5
        ? Curves.easeInOut.transform(min(1, t / 0.4))
        : 1 - Curves.easeInOut.transform(min(1, (t - 0.5) / 0.4));
    final at = Offset.lerp(grip, top, up)!;
    canvas
      ..drawLine(grip, at, line)
      ..drawCircle(at, 6, fill)
      ..drawCircle(at, radius - 2, line);
  }

  @override
  bool shouldRepaint(_DragPainter oldDelegate) => oldDelegate.color != color;
}

/// Dims everything but the insides of [marks], and draws them.
class _SpotlightPainter extends CustomPainter {
  const _SpotlightPainter(this.marks, this.color);

  final List<RRect> marks;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    var shade = Path()..addRect(Offset.zero & size);
    for (final mark in marks) {
      shade = Path.combine(
        PathOperation.difference,
        shade,
        Path()..addRRect(mark),
      );
    }
    canvas.drawPath(shade, Paint()..color = const Color(0xC0000000));
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..color = color;
    for (final mark in marks) {
      canvas.drawRRect(mark, line);
    }
  }

  @override
  bool shouldRepaint(_SpotlightPainter oldDelegate) =>
      !listEquals(oldDelegate.marks, marks) || oldDelegate.color != color;
}

/// Puts the callout under, over or beside [mark], where it doesn't cover it,
/// and keeps it clear of the screen's edges.
class _CalloutPlacement extends SingleChildLayoutDelegate {
  const _CalloutPlacement({required this.mark, required this.padding});

  final Rect mark;
  final EdgeInsets padding;

  static const double _margin = 12;
  static const double _maxWidth = 320;

  Rect _room(Size size) =>
      (padding + const EdgeInsets.all(_margin)).deflateRect(
        Offset.zero & size,
      );

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) {
    final room = _room(constraints.biggest);
    return BoxConstraints(
      maxWidth: max(0, min(_maxWidth, room.width)),
      maxHeight: max(0, room.height),
    );
  }

  @override
  Offset getPositionForChild(Size size, Size childSize) {
    final room = _room(size);
    double within(double value, double low, double high) =>
        max(low, min(value, high));
    Offset at(double left, double top) => Offset(
      within(left, room.left, room.right - childSize.width),
      within(top, room.top, room.bottom - childSize.height),
    );
    final under = at(mark.left, mark.bottom + _margin);
    // Beside it where there is no room under or over, as on a short screen.
    for (final position in [
      under,
      at(mark.left, mark.top - _margin - childSize.height),
      at(mark.left - _margin - childSize.width, mark.top),
      at(mark.right + _margin, mark.top),
    ]) {
      if (!mark.overlaps(position & childSize)) return position;
    }
    return under;
  }

  @override
  bool shouldRelayout(_CalloutPlacement oldDelegate) =>
      oldDelegate.mark != mark || oldDelegate.padding != padding;
}

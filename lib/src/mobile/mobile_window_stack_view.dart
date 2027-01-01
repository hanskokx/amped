import "dart:async";
import "dart:math";

import "package:amped_classic_skin/amped_classic_skin.dart";
import "package:amped_skin/amped_skin.dart";
import "package:flutter/gestures.dart";
import "package:flutter/services.dart";
import "package:material_ui/material_ui.dart";

import "mobile_library_frame.dart";
import "mobile_library_view.dart";
import "mobile_library_window.dart";
import "mobile_menu_guide.dart";
import "mobile_player_screen.dart";
import "mobile_scaled_window.dart";
import "mobile_shell.dart";
import "mobile_video_window.dart";
import "mobile_visualizer.dart";
import "mobile_window_stack.dart";

/// The height of the title bar of a window in the `gen.bmp` or playlist
/// frame, in skin pixels.
const double _frameTitleHeight = 20;

/// A window being moved or resized.
class _Gesture {
  _Gesture({
    required this.window,
    required this.pointer,
    required this.start,
    required this.origin,
    required this.columns,
    required this.rect,
  });

  final SkinWindow window;

  /// Where the finger is now, and was, on the screen.
  Offset pointer;

  /// Where the finger was among the windows, in skin pixels.
  final Offset start;

  /// Where the windows were on the screen's canvas, which stays put under the
  /// finger.
  final Offset origin;

  /// The columns as they showed, and the window's place, when it began.
  final List<List<SkinWindow>> columns;
  final Rect rect;
}

class _Move extends _Gesture {
  _Move({
    required super.window,
    required super.pointer,
    required super.start,
    required super.origin,
    required super.columns,
    required super.rect,
  });

  /// Where it would go: the column and the place in it.
  (int, int)? target;
}

class _Resize extends _Gesture {
  _Resize({
    required super.window,
    required super.pointer,
    required super.start,
    required super.origin,
    required super.columns,
    required super.rect,
  });

  /// Whether the finger has moved: one only held changes nothing.
  bool moved = false;
}

/// The player's windows in their columns. A phone held upright scrolls down
/// through its one column; otherwise the columns scroll across.
class MobileWindowStackView extends StatefulWidget {
  const MobileWindowStackView({
    required this.shell,
    required this.large,
    super.key,
  });

  final MobileShell shell;
  final bool large;

  /// How long windows take to spring out of each other's way.
  static const Duration spring = Duration(milliseconds: 500);

  @override
  State<MobileWindowStackView> createState() => _MobileWindowStackViewState();
}

class _MobileWindowStackViewState extends State<MobileWindowStackView> {
  final ScrollController _scroll = ScrollController();
  final GlobalKey _canvas = GlobalKey();

  _Gesture? _gesture;
  EdgeDraggingAutoScroller? _autoScroller;

  /// Whether windows are springing into place after one was let go.
  bool _settling = false;
  int _settle = 0;

  // What the last build showed, for gestures to work from.
  late PlayerLayout _layout;
  late StackMetrics _metrics;
  late StackArrangement _shown;
  Offset _origin = Offset.zero;
  Size? _viewport;
  Set<SkinWindow>? _open;

  MobileShell get _shell => widget.shell;
  WindowStack get _stack => widget.shell.windows;

  @override
  void initState() {
    super.initState();
    _shell.revealRequest.addListener(_revealRequested);
  }

  @override
  void dispose() {
    _shell.revealRequest.removeListener(_revealRequested);
    _autoScroller?.stopAutoScroll();
    _scroll.dispose();
    super.dispose();
  }

  // --- Layout -------------------------------------------------------------

  Map<SkinWindow, WindowSpec> _specs(PlayerLayout layout) {
    final player = _shell.player;
    final main = _shell.fullSize(SkinWindow.main);
    Size? sized(SkinWindow window) => _stack.sizeOf(window);
    double? width(SkinWindow window) => sized(window)?.width;
    double? height(SkinWindow window) => sized(window)?.height;
    // No lower than the playlist can be drawn.
    final leastPlaylist = max(
      PlayerLayout.minimumPlaylistHeight,
      main.height,
    );
    return {
      for (final window in stackWindows)
        if (_shell.isWindowVisible(window))
          window: switch (window) {
            SkinWindow.pl when player.plShade => const WindowSpec.fixed(
              SkinWindow.shadeHeight,
            ),
            SkinWindow.pl => WindowSpec.resizable(
              minHeight: leastPlaylist,
              height: leastPlaylist,
              resized: height(window),
              fills: layout.fill,
              width: width(window),
            ),
            SkinWindow.library => WindowSpec.resizable(
              minHeight: main.height * 2,
              height: SkinWindow.library.defaultSize.height,
              resized: height(window),
              width: width(window),
            ),
            SkinWindow.albumArt => WindowSpec.resizable(
              minHeight: main.height,
              height: SkinWindow.albumArt.defaultSize.height,
              resized: height(window),
              width: width(window),
            ),
            SkinWindow.vis => WindowSpec.resizable(
              minHeight: main.height,
              height: PlayerLayout.visHeight,
              resized: height(window),
              fills: layout.fill,
              width: width(window),
            ),
            SkinWindow.video => WindowSpec.resizable(
              minHeight: SkinWindow.minResizableSize.height,
              height: mobileVideoHeight(main.width, player.video?.videoSize),
              resized: height(window),
              width: width(window),
            ),
            _ => WindowSpec.fixed(_shell.baseSize(window).height),
          },
    };
  }

  static List<List<SkinWindow>> _without(
    List<List<SkinWindow>> columns,
    SkinWindow window,
  ) => [
    for (final column in columns)
      [
        for (final other in column)
          if (other != window) other,
      ],
  ];

  /// The windows as they are to show now, with the one being moved or resized
  /// taken into account.
  StackArrangement _arrange() {
    switch (_gesture) {
      case final _Move move when _metrics.specs.containsKey(move.window):
        final others = StackMetrics(
          singleColumn: _metrics.singleColumn,
          columnHeight: _metrics.columnHeight,
          columnWidth: _metrics.columnWidth,
          sideWidth: _metrics.sideWidth,
          maximumWidth: _metrics.maximumWidth,
          specs: {..._metrics.specs}..remove(move.window),
        );
        final base = others.arrange(
          _without(move.columns, move.window),
          keepEmpty: true,
        );
        final point = _local(move.pointer, move.origin);
        final target = _metrics.dropTarget(base, point);
        if (move.target != null && target != move.target) {
          unawaited(HapticFeedback.selectionClick());
        }
        move.target = target;
        return _metrics.arrange(
          StackMetrics.insert(base.columns, move.window, target.$1, target.$2),
          held: move.window,
          keepEmpty: true,
        );
      case final _Resize resize:
        return _metrics.arrange(resize.columns, held: resize.window);
      default:
        return _metrics.arrange(_stack.columns);
    }
  }

  /// [global], a place on the screen, among the windows, in skin pixels.
  Offset _local(Offset global, Offset origin) {
    final box = _canvas.currentContext!.findRenderObject()! as RenderBox;
    return (box.globalToLocal(global) - origin) / _layout.scale;
  }

  // --- Gestures -------------------------------------------------------------

  void _begin(
    SkinWindow window,
    Offset pointer, {
    required bool resize,
  }) {
    final placed = _shown.places[window];
    if (_gesture != null || placed == null) return;
    final columns = _shown.columns;
    final start = _local(pointer, _origin);
    setState(() {
      _settling = false;
      _gesture = resize
          ? _Resize(
              window: window,
              pointer: pointer,
              start: start,
              origin: _origin,
              columns: columns,
              rect: placed.rect,
            )
          : _Move(
              window: window,
              pointer: pointer,
              start: start,
              origin: _origin,
              columns: columns,
              rect: placed.rect,
            );
    });
    final context = _canvas.currentContext;
    if (context != null) {
      _autoScroller = EdgeDraggingAutoScroller(
        Scrollable.of(context),
        onScrollViewScrolled: () {
          // The content moved under the finger.
          final gesture = _gesture;
          if (gesture != null) _update(gesture.window, gesture.pointer);
        },
        velocityScalar: 20,
      );
    }
    if (!resize) unawaited(HapticFeedback.mediumImpact());
  }

  void _update(SkinWindow window, Offset pointer) {
    final gesture = _gesture;
    if (gesture == null || gesture.window != window || !mounted) return;
    gesture.pointer = pointer;
    if (gesture is _Resize) {
      gesture.moved = true;
      _resizeTo(gesture);
    }
    setState(() {});
    // After the frame, when there is as far to scroll as the windows now
    // reach: a finger resting at the edge sends nothing more.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final held = _gesture;
      if (!mounted || held == null || held.window != window) return;
      _autoScroller?.startAutoScrollIfNecessary(
        Rect.fromCenter(center: held.pointer, width: 48, height: 48),
      );
    });
  }

  void _resizeTo(_Resize resize) {
    final spec = _metrics.specs[resize.window];
    if (spec == null) return;
    final moved = _local(resize.pointer, resize.origin) - resize.start;
    final height = (resize.rect.height + moved.dy).roundToDouble().clamp(
      spec.minHeight,
      _metrics.maximumHeight(resize.window),
    );
    var width = _stack.sizeOf(resize.window)?.width ?? 0;
    final widest = _metrics.maximumWidth;
    if (widest != null) {
      final least = _metrics.columnWidth;
      final steps =
          ((resize.rect.width + moved.dx - least) / PlayerLayout.widthStep)
              .round();
      final most = max(
        0,
        ((widest - least) / PlayerLayout.widthStep).floor(),
      );
      width = least + steps.clamp(0, most) * PlayerLayout.widthStep;
    }
    _stack.resize(resize.window, Size(width, height), keep: false);
  }

  void _end(SkinWindow window, {bool cancelled = false}) {
    final gesture = _gesture;
    if (gesture == null || gesture.window != window) return;
    _autoScroller?.stopAutoScroll();
    _autoScroller = null;
    final dropped = gesture is _Move && !cancelled ? _arrange() : null;
    final resized = gesture is _Resize && gesture.moved ? _arrange() : null;
    setState(() {
      _gesture = null;
      _settling = gesture is _Move;
    });
    if (gesture is _Move) {
      final settle = ++_settle;
      Future<void>.delayed(MobileWindowStackView.spring, () {
        if (mounted && settle == _settle) setState(() => _settling = false);
      });
    }
    if (dropped != null) _keep(gesture, dropped);
    if (resized != null) {
      // A window that couldn't grow that far keeps what it got.
      final rect = resized.places[window]?.rect;
      final size = _stack.sizeOf(window);
      if (rect != null && size != null) {
        _stack.resize(window, Size(size.width, rect.height), keep: false);
      }
      unawaited(_stack.save());
      // One now wider than what showed of it comes into view, where it can
      // all be seen at once.
      if (!_layout.singleColumn) _reveal(window);
    }
  }

  /// Keeps what a window let go left: [dropped].
  void _keep(_Gesture move, StackArrangement dropped) {
    final columns = [
      for (final column in dropped.columns)
        if (column.isNotEmpty) column,
    ];
    final before = [
      for (final column in move.columns)
        if (column.isNotEmpty) column,
    ];
    if (columns.toString() == before.toString()) return;
    final window = move.window;
    final spec = _metrics.specs[window];
    final rect = dropped.places[window]!.rect;
    // One cut down to fit where it was dropped stays that size.
    if (spec != null && spec.resizable && !spec.flexible) {
      final size = _stack.sizeOf(window);
      if (size != null && rect.height < min(size.height, move.rect.height)) {
        _stack.resize(window, Size(size.width, rect.height), keep: false);
      }
    }
    _stack.arrange(StackMetrics.keepClosed(columns, _stack.columns));
    unawaited(_stack.save());
  }

  // --- Showing a window -----------------------------------------------------

  void _revealRequested() {
    final window = _shell.revealRequest.value;
    if (window != null) _reveal(window);
  }

  /// Scrolls as little as shows [window], after the frame that places it.
  void _reveal(SkinWindow window) {
    WidgetsBinding.instance
      ..addPostFrameCallback((_) {
        if (!mounted || !_scroll.hasClients) return;
        final rect = _shown.places[window]?.rect;
        if (rect == null) return;
        final scale = _layout.scale;
        final across = !_layout.singleColumn;
        final from = (across
            ? _origin.dx + rect.left * scale
            : rect.top * scale);
        final to = (across
            ? _origin.dx + rect.right * scale
            : rect.bottom * scale);
        final position = _scroll.position;
        // Upright, a shown window is brought clear of the home indicator.
        final view = across ? position.viewportDimension : _viewport!.height;
        var offset = position.pixels;
        if (to > offset + view) offset = to - view;
        if (from < offset) offset = from;
        offset = offset.clamp(0, position.maxScrollExtent);
        if (offset != position.pixels) {
          unawaited(
            _scroll.animateTo(
              offset,
              duration: const Duration(milliseconds: 300),
              curve: Curves.easeOut,
            ),
          );
        }
      })
      ..scheduleFrame();
  }

  // --- Build ----------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final screen = constraints.biggest;
        // Started by the playback service, the app has no window yet: with
        // no screen there is no scale to lay out by.
        if (screen.isEmpty) return const SizedBox.shrink();
        // Windows are placed above the home indicator, and show under it as
        // they scroll by.
        final indicator = MediaQuery.viewPaddingOf(context).bottom;
        final viewport = Size(screen.width, screen.height - indicator);
        // Turning the screen drops what the finger held.
        if (_viewport != null && _viewport != viewport) {
          final held = _gesture;
          if (held != null) {
            _gesture = null;
            _autoScroller?.stopAutoScroll();
            _autoScroller = null;
          }
          if (_scroll.hasClients && viewport.flipped == _viewport) {
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (mounted && _scroll.hasClients) _scroll.jumpTo(0);
            });
          }
        }
        _viewport = viewport;

        final main = _shell.baseSize(SkinWindow.main);
        final layout = _layout = PlayerLayout.fit(
          viewport,
          width: main.width,
          large: widget.large,
        );
        _metrics = StackMetrics(
          singleColumn: layout.singleColumn,
          columnHeight: layout.height,
          columnWidth: main.width,
          sideWidth: layout.sideWidth,
          // Where columns go across, as on a tablet or a phone on its side,
          // a window can be widened to as much as the screen shows. A hair
          // more, so a width the scale was taken from doesn't round down.
          maximumWidth: layout.singleColumn
              ? null
              : (viewport.width / layout.scale + 0.001).floorToDouble(),
          specs: _specs(layout),
        );
        // A window closed under the finger takes its gesture with it.
        if (_gesture case final held?
            when !_metrics.specs.containsKey(held.window)) {
          _gesture = null;
          _autoScroller?.stopAutoScroll();
          _autoScroller = null;
        }
        final gesture = _gesture;
        final open = _metrics.specs.keys.toSet();
        final opened = _open == null ? null : open.difference(_open!);
        _open = open;
        final justOpened =
            opened != null && opened.length == 1 && gesture == null
            ? opened.single
            : null;
        if (justOpened != null) {
          final columns = _metrics.placeOpened(_stack.columns, justOpened);
          if (columns != null) _stack.arrange(columns, notify: false);
        }
        final shown = _shown = _arrange();
        _assignSizes(shown);
        _shell.visualizer.show(_shell.visOpen);

        if (justOpened != null) _reveal(justOpened);

        final scale = layout.scale;
        var content = shown.size * scale;
        // Room past the last column to drop a window into a new one.
        if (gesture is _Move && !layout.singleColumn) {
          content = Size(
            content.width + gesture.rect.width * scale,
            content.height,
          );
        }
        // Windows with room to spare are in the middle; a phone held upright
        // has its from the top.
        final origin = _origin =
            gesture?.origin ??
            Offset(
              max(0, (viewport.width - content.width) / 2),
              layout.singleColumn
                  ? 0
                  : max(
                      0,
                      (viewport.height -
                              max(layout.fill * scale, content.height)) /
                          2,
                    ),
            );
        // A gesture can scroll past the end, so the window goes on growing.
        final slack = gesture == null ? 0.0 : viewport.height / 4;
        final keyboard = MediaQuery.viewInsetsOf(context).bottom;
        final canvas = layout.singleColumn
            ? Size(
                viewport.width,
                max(
                  screen.height,
                  content.height + slack + keyboard + indicator,
                ),
              )
            : Size(
                max(viewport.width, origin.dx + content.width + slack),
                screen.height,
              );

        final held = gesture?.window;
        final order = [
          for (final window in stackWindows)
            if (shown.places.containsKey(window) && window != held) window,
          if (held != null && shown.places.containsKey(held)) held,
        ];
        return ClassicHandheld(
          child: SingleChildScrollView(
            key: const ValueKey("window-stack"),
            controller: _scroll,
            scrollDirection: layout.singleColumn
                ? Axis.vertical
                : Axis.horizontal,
            physics: const ClampingScrollPhysics(),
            child: SizedBox.fromSize(
              key: _canvas,
              size: canvas,
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  for (final window in order)
                    _WindowSlot(
                      key: ValueKey("window-${window.name}"),
                      placed: shown.places[window]!,
                      origin: origin,
                      scale: _layout.scale,
                      at: _positionOf(shown.places[window]!),
                      lifted: gesture is _Move && gesture.window == window,
                      resizing: gesture is _Resize && gesture.window == window,
                      springs:
                          !(gesture is _Move && gesture.window == window) &&
                          (gesture is _Move || _settling),
                      shell: _shell,
                      onBegin: _begin,
                      onUpdate: _update,
                      onEnd: _end,
                    ),
                  if (gesture is _Move)
                    _DropLine(
                      rect: shown.places[gesture.window]!.rect,
                      scale: _layout.scale,
                      origin: origin,
                    ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  /// Where [placed] is drawn, in skin pixels: where its finger takes it when
  /// it is held.
  Offset _positionOf(PlacedWindow placed) {
    final gesture = _gesture;
    if (gesture is _Move && gesture.window == placed.window) {
      return gesture.rect.topLeft +
          _local(gesture.pointer, gesture.origin) -
          gesture.start;
    }
    return placed.rect.topLeft;
  }

  /// Tells the windows that fill their places how big they are.
  void _assignSizes(StackArrangement shown) {
    for (final MapEntry(key: window, value: placed) in shown.places.entries) {
      final size = placed.rect.size;
      switch (window) {
        case SkinWindow.pl:
          // A shaded one keeps the height it opens to.
          _shell.playlistSize = _shell.player.plShade
              ? Size(size.width, _shell.playlistSize.height)
              : size;
        case SkinWindow.vis:
          _shell.visSize = size;
        case SkinWindow.albumArt:
          _shell.albumArtSize = size;
        case SkinWindow.library:
          _shell.librarySize = size;
        case SkinWindow.video:
          _shell.videoWindowSize = size;
        default:
          break;
      }
    }
  }
}

/// [child] with [anchor] on it, where the first-run guide has one.
class _Guided extends StatelessWidget {
  const _Guided(this.anchor, this.child);

  final GlobalKey? anchor;
  final Widget child;

  @override
  Widget build(BuildContext context) =>
      anchor == null ? child : KeyedSubtree(key: anchor, child: child);
}

/// One window of the stack, at its place, or where a finger has taken it.
class _WindowSlot extends StatelessWidget {
  const _WindowSlot({
    super.key,
    required this.placed,
    required this.origin,
    required this.scale,
    required this.at,
    required this.lifted,
    required this.resizing,
    required this.springs,
    required this.shell,
    required this.onBegin,
    required this.onUpdate,
    required this.onEnd,
  });

  final PlacedWindow placed;
  final Offset origin;
  final double scale;

  /// Its top left, in skin pixels.
  final Offset at;

  /// Whether a finger holds it.
  final bool lifted;

  /// Whether a finger is resizing it.
  final bool resizing;

  /// Whether it springs to where it goes, not jumps.
  final bool springs;
  final MobileShell shell;
  final void Function(SkinWindow window, Offset at, {required bool resize})
  onBegin;
  final void Function(SkinWindow window, Offset at) onUpdate;
  final void Function(SkinWindow window, {bool cancelled}) onEnd;

  @override
  Widget build(BuildContext context) {
    final window = placed.window;
    return AnimatedPositioned(
      duration: springs ? MobileWindowStackView.spring : Duration.zero,
      curve: const ElasticOutCurve(0.9),
      left: origin.dx + at.dx * scale,
      top: origin.dy + at.dy * scale,
      child: _LiftedWindow(
        lifted: lifted,
        child: DecoratedBox(
          key: resizing ? ValueKey("resizing-${window.name}") : null,
          position: DecorationPosition.foreground,
          decoration: BoxDecoration(
            border: resizing
                ? Border.all(color: const Color(0xFFFFFFFF), width: 2)
                : null,
          ),
          child: _StackedWindow(
            window: window,
            size: placed.rect.size,
            scale: scale,
            shell: shell,
            onBegin: onBegin,
            onUpdate: onUpdate,
            onEnd: onEnd,
          ),
        ),
      ),
    );
  }
}

/// A thin line under the window the held one would be dropped below.
class _DropLine extends StatelessWidget {
  const _DropLine({
    required this.rect,
    required this.scale,
    required this.origin,
  });

  final Rect rect;
  final double scale;
  final Offset origin;

  @override
  Widget build(BuildContext context) {
    const thickness = 3.0;
    return AnimatedPositioned(
      key: const ValueKey("drop-line"),
      duration: const Duration(milliseconds: 150),
      curve: Curves.easeOut,
      left: origin.dx + rect.left * scale,
      top: max(0, origin.dy + rect.top * scale - thickness / 2),
      width: rect.width * scale,
      height: thickness,
      child: const IgnorePointer(
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: Color(0xFFFFFFFF),
            borderRadius: BorderRadius.all(Radius.circular(thickness / 2)),
            boxShadow: [BoxShadow(color: Color(0xCCFF9ED8), blurRadius: 6)],
          ),
        ),
      ),
    );
  }
}

/// A window of the stack, in its skin, with its title bar, close and resize
/// handles.
class _StackedWindow extends StatelessWidget {
  const _StackedWindow({
    required this.window,
    required this.size,
    required this.scale,
    required this.shell,
    required this.onBegin,
    required this.onUpdate,
    required this.onEnd,
  });

  final SkinWindow window;
  final Size size;
  final double scale;
  final MobileShell shell;
  final void Function(SkinWindow window, Offset at, {required bool resize})
  onBegin;
  final void Function(SkinWindow window, Offset at) onUpdate;
  final void Function(SkinWindow window, {bool cancelled}) onEnd;

  @override
  Widget build(BuildContext context) {
    final shaded = window == SkinWindow.pl && shell.player.plShade;
    final library = window == SkinWindow.library;
    // Their bottom edges have nothing else, so all of one takes a drag.
    final wholeEdge =
        library || window == SkinWindow.vis || window == SkinWindow.albumArt;
    final resizable =
        wholeEdge ||
        window == SkinWindow.video ||
        window == SkinWindow.pl && !shaded;
    // The Media Library draws its own frame, which stops growing before the
    // player's windows do.
    final libraryScale = MobileLibraryFrame.scaleFor(size.width * scale);
    void pickUp(Offset at) => onBegin(window, at, resize: false);
    void move(Offset at) => onUpdate(window, at);
    void drop() => onEnd(window);
    void cancel() => onEnd(window, cancelled: true);

    return SizedBox.fromSize(
      size: size * scale,
      child: Stack(
        children: [
          if (library) ...[
            Positioned.fill(child: MobileLibraryView(shell: shell)),
            Positioned(
              key: const ValueKey("title-library"),
              left: 4 * libraryScale,
              top: 0,
              right: MobileLibraryFrame.closeTarget,
              height: _frameTitleHeight * libraryScale,
              child: _TitleGestures(
                onPickUp: pickUp,
                onMove: move,
                onDrop: drop,
                onCancel: cancel,
              ),
            ),
          ] else
            ScaledSkinWindow(
              size: size,
              scale: scale,
              shape: shell.windowShape(window),
              child: _TitleBar(
                shell: shell,
                window: window,
                onPickUp: pickUp,
                onMove: move,
                onDrop: drop,
                onCancel: cancel,
                child: switch (window) {
                  SkinWindow.main => MainWindowView(host: shell),
                  SkinWindow.eq => EqWindow(host: shell),
                  SkinWindow.pl => PlWindow(host: shell),
                  SkinWindow.vis => MobileVisWindow(shell: shell),
                  SkinWindow.video => MobileVideoWindow(shell: shell),
                  _ => MobileAlbumArtFrame(shell),
                },
              ),
            ),
          // Over the frame and not scaled with it, so it stays sharp.
          if (window == SkinWindow.albumArt)
            Positioned(
              left: embedWindowInsets.left * scale,
              top: embedWindowInsets.top * scale,
              right: embedWindowInsets.right * scale,
              bottom: embedWindowInsets.bottom * scale,
              child: ClipRect(child: MobileAlbumArtContent(shell: shell)),
            ),
          // The skin's close button is nine pixels: all of the corner it is
          // in closes. The library's frame has its own.
          if (window != SkinWindow.main && !library)
            Positioned(
              top: 0,
              right: 0,
              // The equalizer's and playlist's windowshade button is right
              // beside theirs: the skin's own width, to its edge, is left.
              width: window == SkinWindow.eq || window == SkinWindow.pl
                  ? 11 * scale
                  : MobileLibraryFrame.closeTarget,
              // Not past a shaded window, onto the one under it.
              height: min(
                size.height * scale,
                max(
                  _frameTitleHeight * scale,
                  MobileLibraryFrame.closeMinHeight,
                ),
              ),
              child: Semantics(
                button: true,
                label: shell.localizations.mlTouchClose,
                child: GestureDetector(
                  key: ValueKey("close-${window.name}"),
                  behavior: HitTestBehavior.opaque,
                  onTap: () => shell.setOpen(window, false),
                ),
              ),
            ),
          // Where the first-run guide points on the visualizer's edge.
          if (window == SkinWindow.vis)
            Positioned(
              right: 0,
              bottom: 0,
              width: 22 * scale,
              height: embedWindowInsets.bottom * scale,
              child: _Guided(
                MobileGuideAnchors.maybeOf(context)?.visCorner,
                const SizedBox.expand(),
              ),
            ),
          if (resizable)
            Positioned(
              right: 0,
              bottom: 0,
              // The corner the skins draw their grip in, or the whole edge.
              left: wholeEdge ? 0 : null,
              width: wholeEdge ? null : 22 * scale,
              height: wholeEdge
                  ? embedWindowInsets.bottom * (library ? libraryScale : scale)
                  : 24 * scale,
              child: _Guided(
                window == SkinWindow.pl
                    ? MobileGuideAnchors.maybeOf(context)?.playlistCorner
                    : null,
                _ResizeHandle(
                  key: ValueKey("resize-${window.name}"),
                  onStart: (at) => onBegin(window, at, resize: true),
                  onUpdate: move,
                  onEnd: drop,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// A window picked up stands out from the others.
class _LiftedWindow extends StatelessWidget {
  const _LiftedWindow({required this.lifted, required this.child});

  final bool lifted;
  final Widget child;

  @override
  Widget build(BuildContext context) => AnimatedScale(
    scale: lifted ? 1.02 : 1,
    duration: const Duration(milliseconds: 150),
    child: DecoratedBox(
      decoration: BoxDecoration(
        boxShadow: [
          if (lifted)
            // Only around the window: a skin's cut-outs show what is behind.
            const BoxShadow(
              blurStyle: BlurStyle.outer,
              color: Color(0xB3000000),
              blurRadius: 18,
              offset: Offset(0, 8),
            ),
        ],
      ),
      child: Opacity(opacity: lifted ? 0.85 : 1, child: child),
    ),
  );
}

/// A window's title bar under a finger: a double tap shades or unshades the
/// window, as a double click does on desktop, and a long press picks it up.
/// It keeps clear of the title bar's buttons.
class _TitleBar extends StatelessWidget {
  const _TitleBar({
    required this.shell,
    required this.window,
    required this.onPickUp,
    required this.onMove,
    required this.onDrop,
    required this.onCancel,
    required this.child,
  });

  final MobileShell shell;
  final SkinWindow window;
  final ValueChanged<Offset> onPickUp, onMove;
  final VoidCallback onDrop, onCancel;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final width = shell.baseSize(window).width;
    // A shaded main window and equalizer have controls along most of theirs.
    final (left, right) = switch (window) {
      SkinWindow.main when shell.player.windowShade => (32.0, 74.0),
      SkinWindow.eq when shell.player.eqShade => (4.0, 58.0),
      SkinWindow.main || SkinWindow.eq || SkinWindow.pl => (32.0, width - 45),
      _ => (4.0, width - 14),
    };
    final height = switch (window) {
      SkinWindow.main || SkinWindow.eq => SkinWindow.shadeHeight,
      SkinWindow.pl when shell.player.plShade => SkinWindow.shadeHeight,
      _ => _frameTitleHeight,
    };
    final shades =
        window == SkinWindow.main ||
        window == SkinWindow.eq ||
        window == SkinWindow.pl;
    final anchors = MobileGuideAnchors.maybeOf(context);
    return Stack(
      children: [
        child,
        Positioned(
          key: ValueKey("title-${window.name}"),
          left: left,
          top: 0,
          width: right - left,
          height: height,
          child: _Guided(
            switch (window) {
              SkinWindow.main => anchors?.mainTitle,
              SkinWindow.pl => anchors?.playlistTitle,
              _ => null,
            },
            _TitleGestures(
              onDoubleTap: shades ? () => shell.toggleShade(window) : null,
              onPickUp: onPickUp,
              onMove: onMove,
              onDrop: onDrop,
              onCancel: onCancel,
            ),
          ),
        ),
      ],
    );
  }
}

/// What a title bar does under a finger.
class _TitleGestures extends StatelessWidget {
  const _TitleGestures({
    required this.onPickUp,
    required this.onMove,
    required this.onDrop,
    required this.onCancel,
    this.onDoubleTap,
  });

  final ValueChanged<Offset> onPickUp, onMove;
  final VoidCallback onDrop, onCancel;
  final VoidCallback? onDoubleTap;

  @override
  Widget build(BuildContext context) => Listener(
    onPointerCancel: (_) => onCancel(),
    child: GestureDetector(
      behavior: HitTestBehavior.translucent,
      onDoubleTap: onDoubleTap,
      onLongPressStart: (details) => onPickUp(details.globalPosition),
      onLongPressMoveUpdate: (details) => onMove(details.globalPosition),
      onLongPressEnd: (_) => onDrop(),
    ),
  );
}

/// The grip a resizable window is stretched by. It takes the finger as soon
/// as it lands, so the windows can't scroll instead. A drag stretches at
/// once; a finger held still takes hold of the window, ready to.
class _ResizeHandle extends StatefulWidget {
  const _ResizeHandle({
    required this.onStart,
    required this.onUpdate,
    required this.onEnd,
    super.key,
  });

  final ValueChanged<Offset> onStart, onUpdate;
  final VoidCallback onEnd;

  @override
  State<_ResizeHandle> createState() => _ResizeHandleState();
}

class _ResizeHandleState extends State<_ResizeHandle> {
  /// How far a finger moves before the window follows it.
  static const double _slop = 2;

  int? _pointer;
  Offset _down = Offset.zero;
  bool _dragging = false;
  bool _moved = false;
  Timer? _hold;

  void _take() {
    _hold?.cancel();
    _dragging = true;
    widget.onStart(_down);
  }

  @override
  void dispose() {
    _hold?.cancel();
    super.dispose();
  }

  void _release(PointerEvent event) {
    if (event.pointer != _pointer) return;
    _hold?.cancel();
    _pointer = null;
    if (!_dragging) return;
    _dragging = false;
    widget.onEnd();
  }

  @override
  Widget build(BuildContext context) => RawGestureDetector(
    gestures: {
      EagerGestureRecognizer:
          GestureRecognizerFactoryWithHandlers<EagerGestureRecognizer>(
            EagerGestureRecognizer.new,
            (_) {},
          ),
    },
    child: Listener(
      behavior: HitTestBehavior.opaque,
      onPointerDown: (event) {
        if (_pointer != null) return;
        _pointer = event.pointer;
        _down = event.position;
        _moved = false;
        _hold = Timer(kLongPressTimeout, () {
          unawaited(HapticFeedback.mediumImpact());
          _take();
        });
      },
      onPointerMove: (event) {
        if (event.pointer != _pointer) return;
        if (!_moved) {
          if ((event.position - _down).distance < _slop) return;
          _moved = true;
          if (!_dragging) _take();
        }
        widget.onUpdate(event.position);
      },
      onPointerUp: _release,
      onPointerCancel: _release,
    ),
  );
}

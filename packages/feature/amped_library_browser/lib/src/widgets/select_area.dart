import "dart:async";
import "dart:math";

import "package:flutter/gestures.dart";
import "package:flutter/services.dart";
import "package:flutter/widgets.dart";

/// What a row or a tile stands for among the picks of the Media Library.
typedef BoxPick = ({PickKind kind, String name});

/// The sets of picks a box or a click can change.
enum PickKind { artists, albums, series, categories, lists, tracks }

/// Changes the picks of one [PickKind] to what a box covers.
abstract interface class BoxPicker {
  /// A drag begins; with [additive], what is picked now stays.
  void startBox(PickKind kind, {required bool additive});

  /// The box covers [names].
  void boxed(PickKind kind, Set<String> names);

  /// The button was released.
  void endBox();

  /// Picks nothing of [kind], as a click on empty space does.
  void clearPicks(PickKind kind);
}

/// Gives the [SelectArea]s below it the picks they change.
class BoxPickerScope extends InheritedWidget {
  const BoxPickerScope({
    required this.picker,
    required super.child,
    super.key,
  });

  final BoxPicker picker;

  static BoxPicker? of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<BoxPickerScope>()?.picker;

  @override
  bool updateShouldNotify(BoxPickerScope oldWidget) =>
      picker != oldWidget.picker;
}

/// Where the items of a scrolling list or grid are, built or not.
sealed class SelectGeometry {
  const SelectGeometry();

  /// The items, of [count], that [box] touches, in the coordinates of the
  /// scrolled content of an area [width] wide.
  Iterable<int> hit(Rect box, double width, int count);
}

/// Rows of one height, across the whole width.
class RowGeometry extends SelectGeometry {
  const RowGeometry(this.height);

  final double height;

  @override
  Iterable<int> hit(Rect box, double width, int count) sync* {
    final first = max(0, box.top ~/ height);
    for (var i = first; i < count && i * height < box.bottom; i++) {
      yield i;
    }
  }
}

/// Tiles as `SliverGridDelegateWithMaxCrossAxisExtent` lays them out.
class TileGeometry extends SelectGeometry {
  const TileGeometry({
    required this.maxWidth,
    required this.height,
    required this.spacing,
    required this.padding,
  });

  final double maxWidth;

  /// How tall a tile is, given how wide it came out.
  final double Function(double width) height;
  final double spacing;
  final double padding;

  @override
  Iterable<int> hit(Rect box, double width, int count) sync* {
    final usable = max(0, width - 2 * padding);
    final across = max(1, (usable / (maxWidth + spacing)).ceil());
    final tile = max(0, usable - spacing * (across - 1)) / across;
    final tall = height(tile.toDouble());
    for (var i = 0; i < count; i++) {
      final at = Offset(
        padding + (i % across) * (tile + spacing),
        padding + (i ~/ across) * (tall + spacing),
      );
      if (at.dy >= box.bottom) return;
      if (box.overlaps(at & Size(tile.toDouble(), tall))) yield i;
    }
  }
}

/// A scrolling list or grid whose picks follow the mouse: a drag draws a box
/// and picks what it touches (added to the picks with Ctrl, Cmd or Shift),
/// and a click on empty space picks nothing.
///
/// A row that can itself be dragged takes the drag first, so there the box
/// starts from empty space.
class SelectArea extends StatefulWidget {
  const SelectArea({
    required this.controller,
    required this.geometry,
    required this.picks,
    required this.color,
    required this.child,
    super.key,
  });

  final ScrollController controller;
  final SelectGeometry geometry;

  /// What each item stands for, in order; null for one that picks nothing of
  /// its own, such as the row for all.
  final List<BoxPick?> picks;

  /// The color of the box.
  final Color color;
  final Widget child;

  @override
  State<SelectArea> createState() => _SelectAreaState();
}

class _SelectAreaState extends State<SelectArea> {
  /// Where the drag began, in the content, and the pointer, in the area.
  Offset? _from;
  Offset _to = Offset.zero;
  PickKind? _kind;
  Timer? _scrolling;
  BoxPicker? _picker;

  double get _offset =>
      widget.controller.hasClients ? widget.controller.offset : 0;

  double get _width => context.size?.width ?? 0;

  Iterable<BoxPick> _under(Rect box) sync* {
    final picks = widget.picks;
    for (final i in widget.geometry.hit(box, _width, picks.length)) {
      if (picks[i] case final pick?) yield pick;
    }
  }

  Rect get _box =>
      Rect.fromPoints(_from ?? Offset.zero, _to.translate(0, _offset));

  void _start(DragStartDetails details) {
    final picks = widget.picks.nonNulls;
    if (picks.isEmpty) return;
    final at = details.localPosition;
    _from = at.translate(0, _offset);
    _to = at;
    // A box that begins on an item is of its kind.
    _kind = _under(_from! & const Size(1, 1)).firstOrNull?.kind;
    _scrolling = Timer.periodic(const Duration(milliseconds: 50), (_) {
      _autoScroll();
    });
    _select();
  }

  void _update(DragUpdateDetails details) {
    if (_from == null) return;
    _to = details.localPosition;
    _select();
  }

  void _select() {
    final covered = _under(_box).toList();
    var kind = _kind;
    if (kind == null) {
      kind = covered.firstOrNull?.kind;
      if (kind != null) _kind = kind;
    }
    if (kind != null) {
      if (_picker == null) {
        final keyboard = HardwareKeyboard.instance;
        _picker = BoxPickerScope.of(context)
          ?..startBox(
            kind,
            additive:
                keyboard.isControlPressed ||
                keyboard.isMetaPressed ||
                keyboard.isShiftPressed,
          );
      }
      _picker?.boxed(kind, {
        for (final pick in covered)
          if (pick.kind == kind) pick.name,
      });
    }
    setState(() {});
  }

  /// Scrolls on while the pointer is held above or below the area.
  void _autoScroll() {
    final height = context.size?.height ?? 0;
    final past = _to.dy < 0 ? _to.dy : max(0.0, _to.dy - height);
    if (past == 0 || !widget.controller.hasClients) return;
    final position = widget.controller.position;
    final to = (position.pixels + past.clamp(-40, 40)).clamp(
      position.minScrollExtent,
      position.maxScrollExtent,
    );
    if (to == position.pixels) return;
    position.jumpTo(to);
    _select();
  }

  void _end() {
    _scrolling?.cancel();
    _scrolling = null;
    _picker?.endBox();
    _picker = null;
    if (mounted) setState(() => _from = null);
  }

  void _tap(TapUpDetails details) {
    final keyboard = HardwareKeyboard.instance;
    if (keyboard.isControlPressed ||
        keyboard.isMetaPressed ||
        keyboard.isShiftPressed) {
      return;
    }
    final at = details.localPosition.translate(0, _offset);
    final onItem = widget.geometry
        .hit(at & const Size(1, 1), _width, widget.picks.length)
        .isNotEmpty;
    final kind = widget.picks.nonNulls.firstOrNull?.kind;
    if (!onItem && kind != null) BoxPickerScope.of(context)?.clearPicks(kind);
  }

  @override
  void dispose() {
    _scrolling?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (BoxPickerScope.of(context) == null) return widget.child;
    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onTapUp: _tap,
      child: RawGestureDetector(
        behavior: HitTestBehavior.translucent,
        gestures: {
          PanGestureRecognizer:
              GestureRecognizerFactoryWithHandlers<PanGestureRecognizer>(
                () => PanGestureRecognizer(
                  supportedDevices: {PointerDeviceKind.mouse},
                ),
                (recognizer) => recognizer
                  ..dragStartBehavior = DragStartBehavior.down
                  ..onStart = _start
                  ..onUpdate = _update
                  ..onEnd = ((_) => _end())
                  ..onCancel = _end,
              ),
        },
        child: ListenableBuilder(
          listenable: widget.controller,
          builder: (context, child) => CustomPaint(
            foregroundPainter: _from == null
                ? null
                : _BoxPainter(_box.shift(Offset(0, -_offset)), widget.color),
            child: child,
          ),
          child: widget.child,
        ),
      ),
    );
  }
}

class _BoxPainter extends CustomPainter {
  const _BoxPainter(this.box, this.color);

  final Rect box;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final shown = box.intersect(Offset.zero & size);
    canvas
      ..drawRect(shown, Paint()..color = color.withAlpha(45))
      ..drawRect(
        shown,
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke,
      );
  }

  @override
  bool shouldRepaint(_BoxPainter old) => box != old.box || color != old.color;
}

import "dart:math" as math;

import "package:amped_platform_ui/amped_platform_ui.dart";
import "package:flutter/gestures.dart";
import "package:flutter/services.dart";
import "package:material_ui/material_ui.dart";

/// One device of the cast list: a pill filled to [level]. With [onLevel] and a
/// level it is a slider: a sideways drag, or the left and right arrows, move
/// the level. A drag moves it by the distance dragged, so a tap never does.
class CastDeviceRow extends StatefulWidget {
  const CastDeviceRow({
    required this.icon,
    required this.name,
    this.detail,
    this.selected = false,
    this.level,
    this.onLevel,
    this.levelLabel,
    this.onTap,
    super.key,
  });

  final Widget icon;
  final String name;

  /// What the device is or is doing, under its name.
  final String? detail;
  final bool selected;

  /// How full the row is, 0..1; null for no fill.
  final double? level;
  final ValueChanged<double>? onLevel;

  /// What a screen reader calls the slider.
  final String? levelLabel;
  final VoidCallback? onTap;

  @override
  State<CastDeviceRow> createState() => _CastDeviceRowState();
}

class _CastDeviceRowState extends State<CastDeviceRow> {
  static const double _minHeight = 52;
  static const double _step = 0.05;

  final FocusNode _focus = FocusNode();

  /// The level under the finger, until the drag ends.
  double? _dragged;

  /// Where the drag in hand began, and whether it goes sideways, once it has
  /// moved far enough to tell.
  Offset _from = Offset.zero;
  bool? _sideways;

  bool get _slides => widget.onLevel != null && widget.level != null;

  @override
  void didUpdateWidget(CastDeviceRow oldWidget) {
    super.didUpdateWidget(oldWidget);
    // The cast ended under the finger.
    if (!_slides) _dragged = null;
  }

  @override
  void dispose() {
    _focus.dispose();
    super.dispose();
  }

  void _moveTo(double level) => widget.onLevel!(level.clamp(0.0, 1.0));

  void _pointerDown(PointerDownEvent event) {
    _from = event.position;
    _sideways = null;
  }

  /// Judged from the pointer itself: a sideways drag reports only how far it
  /// went across, so a slanted one down the list, which ends up here when
  /// there is nothing to scroll, would look like any other.
  void _pointerMoved(PointerMoveEvent event) {
    if (_sideways != null) return;
    final moved = event.position - _from;
    if (moved.distance >= 8) _sideways = moved.dx.abs() > moved.dy.abs();
  }

  void _drag(double by) {
    // With nothing to scroll, a vertical drag ends up here too.
    if (by == 0) return;
    final level = ((_dragged ?? widget.level!) + by).clamp(0.0, 1.0);
    setState(() => _dragged = level);
    widget.onLevel!(level);
  }

  void _dragEnded() => setState(() => _dragged = null);

  KeyEventResult _key(FocusNode node, KeyEvent event) {
    if (event is KeyUpEvent) return KeyEventResult.ignored;
    final by = event.logicalKey == LogicalKeyboardKey.arrowRight
        ? _step
        : event.logicalKey == LogicalKeyboardKey.arrowLeft
        ? -_step
        : null;
    if (by == null) return KeyEventResult.ignored;
    _moveTo(widget.level! + by);
    return KeyEventResult.handled;
  }

  static String _percent(double level) =>
      "${(level.clamp(0.0, 1.0) * 100).round()}%";

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final level = _dragged ?? widget.level;
    final percent = _slides ? _percent(level!) : null;
    final content = Stack(
      fit: StackFit.expand,
      children: [
        _RowContent(row: widget, percent: percent, color: colors.onSurface),
        if (level != null && level > 0)
          // The same words over the fill, in the color that reads there.
          IgnorePointer(
            child: ExcludeSemantics(
              child: ClipRect(
                clipper: _LevelClipper(level),
                child: ColoredBox(
                  color: colors.inverseSurface,
                  child: _RowContent(
                    row: widget,
                    percent: percent,
                    color: colors.onInverseSurface,
                  ),
                ),
              ),
            ),
          ),
      ],
    );
    // Tall enough for two lines of the user's text size.
    final scaler = MediaQuery.textScalerOf(context);
    final height = math.max(
      _minHeight,
      (scaler.scale(14) + scaler.scale(11)) * 1.25 + 16,
    );
    return SizedBox(
      height: height,
      child: PlatformMaterial(
        color: colors.surfaceContainerHighest,
        shape: const StadiumBorder(),
        clipBehavior: Clip.antiAlias,
        child: !_slides
            ? Semantics(
                button: widget.onTap != null,
                selected: widget.selected,
                child: PlatformInkWell(onTap: widget.onTap, child: content),
              )
            : Semantics(
                slider: true,
                selected: widget.selected,
                label: widget.levelLabel,
                value: percent,
                increasedValue: _percent(level! + _step),
                decreasedValue: _percent(level - _step),
                onIncrease: () => _moveTo(level + _step),
                onDecrease: () => _moveTo(level - _step),
                excludeSemantics: true,
                child: Focus(
                  focusNode: _focus,
                  onKeyEvent: _key,
                  child: LayoutBuilder(
                    builder: (context, constraints) => Listener(
                      onPointerDown: _pointerDown,
                      onPointerMove: _pointerMoved,
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        dragStartBehavior: DragStartBehavior.down,
                        onTap: _focus.requestFocus,
                        onHorizontalDragStart: (_) => _focus.requestFocus(),
                        onHorizontalDragUpdate: (details) {
                          if (_sideways ?? false) {
                            _drag(details.delta.dx / constraints.maxWidth);
                          }
                        },
                        onHorizontalDragEnd: (_) => _dragEnded(),
                        onHorizontalDragCancel: _dragEnded,
                        child: content,
                      ),
                    ),
                  ),
                ),
              ),
      ),
    );
  }
}

/// The icon, words and check mark of a row, in [color].
class _RowContent extends StatelessWidget {
  const _RowContent({
    required this.row,
    required this.percent,
    required this.color,
  });

  final CastDeviceRow row;
  final String? percent;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final detail = row.detail;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: IconTheme(
        data: IconThemeData(color: color, size: 22),
        child: DefaultTextStyle(
          style: TextStyle(color: color, fontSize: 14, height: 1.25),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          child: Row(
            spacing: 12,
            children: [
              SizedBox.square(dimension: 22, child: row.icon),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(row.name),
                    if (detail != null)
                      Text(detail, style: const TextStyle(fontSize: 11)),
                  ],
                ),
              ),
              if (percent != null)
                Text(percent!, style: const TextStyle(fontSize: 12)),
              if (row.selected) const PlatformGlyph(Icons.check),
            ],
          ),
        ),
      ),
    );
  }
}

class _LevelClipper extends CustomClipper<Rect> {
  const _LevelClipper(this.level);

  final double level;

  @override
  Rect getClip(Size size) =>
      Offset.zero & Size(size.width * level, size.height);

  @override
  bool shouldReclip(_LevelClipper old) => old.level != level;
}

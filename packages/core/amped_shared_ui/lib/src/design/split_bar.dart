import "package:flutter/services.dart";
import "package:flutter/widgets.dart";

/// The bar between two panes. Dragging it reports the distance moved in
/// pixels to [onDrag]; the arrow keys along its axis report -1 or 1 to
/// [onNudge]. It draws what [builder] returns, told whether the pointer is
/// over it or it has focus.
class SplitBar extends StatefulWidget {
  const SplitBar({
    required this.axis,
    required this.semanticLabel,
    required this.thickness,
    required this.onDrag,
    required this.builder,
    this.onNudge,
    super.key,
  });

  /// The direction the panes sit in: [Axis.horizontal] is a vertical bar
  /// between a left and a right pane.
  final Axis axis;

  /// What a screen reader says of the bar.
  final String semanticLabel;

  /// The bar's width, or its height when the panes sit in a column.
  final double thickness;

  final ValueChanged<double> onDrag;

  /// Told -1 or 1 when an arrow key moves the bar; null leaves the bar
  /// without keyboard control and out of the focus order.
  final ValueChanged<int>? onNudge;

  final Widget Function(BuildContext context, bool lit) builder;

  @override
  State<SplitBar> createState() => _SplitBarState();
}

class _SplitBarState extends State<SplitBar> {
  bool _over = false;
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    final horizontal = widget.axis == Axis.horizontal;
    final nudge = widget.onNudge;
    return Focus(
      canRequestFocus: nudge != null,
      onFocusChange: (on) => setState(() => _focused = on),
      onKeyEvent: (node, event) {
        if (nudge == null ||
            (event is! KeyDownEvent && event is! KeyRepeatEvent)) {
          return KeyEventResult.ignored;
        }
        final key = event.logicalKey;
        final less = horizontal
            ? LogicalKeyboardKey.arrowLeft
            : LogicalKeyboardKey.arrowUp;
        final more = horizontal
            ? LogicalKeyboardKey.arrowRight
            : LogicalKeyboardKey.arrowDown;
        if (key == less) {
          nudge(-1);
          return KeyEventResult.handled;
        }
        if (key == more) {
          nudge(1);
          return KeyEventResult.handled;
        }
        return KeyEventResult.ignored;
      },
      child: Semantics(
        label: widget.semanticLabel,
        child: MouseRegion(
          cursor: horizontal
              ? SystemMouseCursors.resizeColumn
              : SystemMouseCursors.resizeRow,
          onEnter: (_) => setState(() => _over = true),
          onExit: (_) => setState(() => _over = false),
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onHorizontalDragUpdate: horizontal
                ? (d) => widget.onDrag(d.delta.dx)
                : null,
            onVerticalDragUpdate: horizontal
                ? null
                : (d) => widget.onDrag(d.delta.dy),
            child: SizedBox(
              width: horizontal ? widget.thickness : null,
              height: horizontal ? null : widget.thickness,
              child: widget.builder(context, _over || _focused),
            ),
          ),
        ),
      ),
    );
  }
}

import "package:material_ui/material_ui.dart";

import "split_bar.dart";

/// Two panes along [axis] with a bar between them that is dragged to resize
/// them. [Axis.horizontal] puts [first] left of [second].
class SplitPane extends StatefulWidget {
  const SplitPane({
    required this.axis,
    required this.first,
    required this.second,
    required this.resizeLabel,
    super.key,
  });

  final Axis axis;
  final Widget first;
  final Widget second;

  /// What a screen reader says of the bar.
  final String resizeLabel;

  @override
  State<SplitPane> createState() => _SplitPaneState();
}

class _SplitPaneState extends State<SplitPane> {
  // The share of the space the first pane has.
  double _ratio = 0.5;

  static const double _bar = 8;
  static const double _least = 120;

  @override
  Widget build(BuildContext context) {
    final horizontal = widget.axis == Axis.horizontal;
    return LayoutBuilder(
      builder: (context, constraints) {
        final total = horizontal ? constraints.maxWidth : constraints.maxHeight;
        final room = total - _bar;
        final first = (room * _ratio).clamp(
          room < _least * 2 ? 0.0 : _least,
          room < _least * 2 ? room : room - _least,
        );
        final bar = SplitBar(
          axis: widget.axis,
          semanticLabel: widget.resizeLabel,
          thickness: _bar,
          onDrag: (delta) => setState(
            () =>
                _ratio = room <= 0 ? 0.5 : ((first + delta) / room).clamp(0, 1),
          ),
          builder: (context, lit) => Center(
            child: SizedBox(
              width: horizontal ? 1 : null,
              height: horizontal ? null : 1,
              child: ColoredBox(color: Theme.of(context).dividerColor),
            ),
          ),
        );
        final children = [
          SizedBox(
            width: horizontal ? first : null,
            height: horizontal ? null : first,
            child: widget.first,
          ),
          bar,
          Expanded(child: widget.second),
        ];
        return horizontal
            ? Row(children: children)
            : Column(children: children);
      },
    );
  }
}

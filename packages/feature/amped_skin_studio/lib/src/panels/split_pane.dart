import "package:material_ui/material_ui.dart";

import "../generated/skin_studio_localizations.dart";

/// Two panes along [axis] with a bar between them that is dragged to resize
/// them. [Axis.horizontal] puts [first] left of [second].
class SplitPane extends StatefulWidget {
  const SplitPane({
    required this.axis,
    required this.first,
    required this.second,
    super.key,
  });

  final Axis axis;
  final Widget first;
  final Widget second;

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
    final l10n = SkinStudioLocalizations.of(context);
    final horizontal = widget.axis == Axis.horizontal;
    return LayoutBuilder(
      builder: (context, constraints) {
        final total = horizontal ? constraints.maxWidth : constraints.maxHeight;
        final room = total - _bar;
        final first = (room * _ratio).clamp(
          room < _least * 2 ? 0.0 : _least,
          room < _least * 2 ? room : room - _least,
        );
        final bar = Semantics(
          label: l10n.skinStudioResizeSplit,
          child: MouseRegion(
            cursor: horizontal
                ? SystemMouseCursors.resizeColumn
                : SystemMouseCursors.resizeRow,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onPanUpdate: (details) => setState(() {
                final delta = horizontal ? details.delta.dx : details.delta.dy;
                _ratio = room <= 0 ? 0.5 : ((first + delta) / room).clamp(0, 1);
              }),
              child: SizedBox(
                width: horizontal ? _bar : null,
                height: horizontal ? null : _bar,
                child: Center(
                  child: SizedBox(
                    width: horizontal ? 1 : null,
                    height: horizontal ? null : 1,
                    child: ColoredBox(color: Theme.of(context).dividerColor),
                  ),
                ),
              ),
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

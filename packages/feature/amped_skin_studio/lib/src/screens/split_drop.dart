import "package:amped_platform_ui/amped_platform_ui.dart";
import "package:amped_theme/amped_theme.dart";
import "package:material_ui/material_ui.dart";

/// The editors' area, which takes a tab dragged onto it: dropped near a side,
/// the tab's file is shown in that half.
class SplitDrop extends StatefulWidget {
  const SplitDrop({
    required this.accepts,
    required this.onDrop,
    required this.child,
    super.key,
  });

  /// Whether the tab of this path can be split off.
  final bool Function(String path) accepts;
  final void Function(String path, AxisDirection side) onDrop;
  final Widget child;

  @override
  State<SplitDrop> createState() => _SplitDropState();
}

class _SplitDropState extends State<SplitDrop> {
  // The half a drag is over.
  AxisDirection? _side;

  /// The side of the area nearest to [at], a point on the screen.
  AxisDirection _sideOf(Offset at) {
    final box = context.findRenderObject()! as RenderBox;
    final local = box.globalToLocal(at);
    final x = local.dx / box.size.width, y = local.dy / box.size.height;
    final edges = {
      AxisDirection.left: x,
      AxisDirection.right: 1 - x,
      AxisDirection.up: y,
      AxisDirection.down: 1 - y,
    };
    return edges.entries.reduce((a, b) => a.value <= b.value ? a : b).key;
  }

  @override
  Widget build(BuildContext context) => DragTarget<String>(
    onWillAcceptWithDetails: (drag) => widget.accepts(drag.data),
    onMove: (drag) {
      if (!widget.accepts(drag.data)) return;
      final side = _sideOf(drag.offset);
      if (side != _side) setState(() => _side = side);
    },
    onLeave: (_) => setState(() => _side = null),
    onAcceptWithDetails: (drag) {
      final side = _sideOf(drag.offset);
      setState(() => _side = null);
      widget.onDrop(drag.data, side);
    },
    builder: (context, over, _) => Stack(
      fit: StackFit.expand,
      children: [
        widget.child,
        if (over.isNotEmpty && _side != null)
          IgnorePointer(
            child: FractionallySizedBox(
              alignment: switch (_side!) {
                AxisDirection.left => Alignment.centerLeft,
                AxisDirection.right => Alignment.centerRight,
                AxisDirection.up => Alignment.topCenter,
                AxisDirection.down => Alignment.bottomCenter,
              },
              widthFactor: axisDirectionToAxis(_side!) == Axis.horizontal
                  ? 0.5
                  : 1,
              heightFactor: axisDirectionToAxis(_side!) == Axis.vertical
                  ? 0.5
                  : 1,
              child: DecoratedBox(
                key: const ValueKey("splitDropZone"),
                decoration: BoxDecoration(
                  color: context.amped.accentSoft.withValues(alpha: 0.18),
                  border: Border.all(color: context.amped.accentSoft),
                ),
              ),
            ),
          ),
      ],
    ),
  );
}

/// The top of a pane of a split: the file's name, dragged back to the tab bar
/// to end the split.
class PaneHeader extends StatelessWidget {
  const PaneHeader({
    required this.path,
    required this.title,
    required this.closeLabel,
    required this.onClose,
    super.key,
  });

  final String path;
  final String title;
  final String closeLabel;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) => Draggable<String>(
    data: path,
    dragAnchorStrategy: pointerDragAnchorStrategy,
    feedback: TabGhost(title),
    child: MouseRegion(
      cursor: SystemMouseCursors.grab,
      child: DecoratedBox(
        decoration: BoxDecoration(
          border: Border(bottom: BorderSide(color: context.amped.line)),
        ),
        child: Padding(
          padding: const EdgeInsets.only(left: 12),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AmpedText.rem(0.8, color: context.amped.muted),
                ),
              ),
              PlatformIconButton(
                tooltip: closeLabel,
                icon: const PlatformGlyph(Icons.close, size: 14),
                visualDensity: VisualDensity.compact,
                onPressed: onClose,
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

/// What follows the pointer while a tab is dragged.
class TabGhost extends StatelessWidget {
  const TabGhost(this.title, {super.key});

  final String title;

  @override
  Widget build(BuildContext context) => PlatformMaterial(
    elevation: 2,
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      child: Text(title, style: Theme.of(context).textTheme.bodyMedium),
    ),
  );
}

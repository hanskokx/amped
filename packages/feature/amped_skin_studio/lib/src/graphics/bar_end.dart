import "dart:math";

import "package:flutter/rendering.dart";
import "package:material_ui/material_ui.dart";

/// [child] at the far end of a docked horizontal toolbar.
///
/// A toolbar's content is laid out in a scroll view that is only as wide as
/// the content, so there is nothing to align in. The width of the toolbar's
/// frame, a stack around that view, is measured after each layout instead.
class BarEnd extends StatefulWidget {
  const BarEnd({required this.child, super.key});

  final Flex child;

  @override
  State<BarEnd> createState() => _BarEndState();
}

class _BarEndState extends State<BarEnd> {
  static const double _margin = 4;

  double _width = 0;

  @override
  Widget build(BuildContext context) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final view = Scrollable.maybeOf(context)?.context.findRenderObject();
      if (view is! RenderBox || !view.hasSize) return;
      var frame = view.parent;
      while (frame != null && frame is! RenderStack) {
        frame = frame.parent;
      }
      if (frame is! RenderStack || !frame.hasSize) return;
      // What is left of the frame after what stands before the content.
      final before =
          view.localToGlobal(Offset.zero).dx -
          frame.localToGlobal(Offset.zero).dx;
      final width = max(0.0, frame.size.width - before - _margin);
      if (width != _width) setState(() => _width = width);
    });
    return ConstrainedBox(
      constraints: BoxConstraints(minWidth: _width),
      child: widget.child,
    );
  }
}

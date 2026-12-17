import "package:flutter/widgets.dart";

import "../model/controller.dart";
import "../model/session.dart";
import "../ui/scope.dart";

/// A part of the studio that keeps its place in the eye when the layout
/// around it changes: where it is put to in the new layout, it travels from
/// where it was, growing or shrinking on the way. Give it [morphKey]'s key,
/// so that it is the same part in either layout, state and all.
class MorphBox extends StatefulWidget {
  const MorphBox({required this.id, required this.child, super.key});

  /// Which part of the studio this is.
  final String id;
  final Widget child;

  /// The key for [id] of [session], the same in every layout.
  static GlobalKey keyFor(
    StudioController controller,
    StudioSession session,
    String id,
  ) => controller.morphKey(session, id);

  @override
  State<MorphBox> createState() => _MorphBoxState();
}

class _MorphBoxState extends State<MorphBox>
    with SingleTickerProviderStateMixin {
  static const Duration duration = Duration(milliseconds: 500);

  late final AnimationController _run = AnimationController(
    vsync: this,
    duration: duration,
  );

  Rect? _from;
  Rect? _to;
  int? _seen;
  bool _scheduled = false;

  @override
  void dispose() {
    _run.dispose();
    super.dispose();
  }

  void _measureAfterLayout() {
    if (_scheduled) return;
    _scheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _scheduled = false;
      if (!mounted) return;
      _measure();
    });
  }

  void _measure() {
    final box = context.findRenderObject();
    if (box is! RenderBox || !box.attached || !box.hasSize) return;
    final controller = StudioScope.read(context);
    final rect = box.localToGlobal(Offset.zero) & box.size;
    final seen = _seen;
    _seen = controller.morphGeneration;
    final last = controller.morphRects[widget.id];
    if (seen != null &&
        seen != controller.morphGeneration &&
        last != null &&
        !controller.reducedMotion &&
        (last.topLeft - rect.topLeft).distance > 1 &&
        rect.width > 0 &&
        rect.height > 0) {
      setState(() {
        _from = last;
        _to = rect;
      });
      _run.forward(from: 0);
    }
    controller.morphRects[widget.id] = rect;
  }

  @override
  Widget build(BuildContext context) {
    _seen ??= StudioScope.read(context).morphGeneration;
    _measureAfterLayout();
    return AnimatedBuilder(
      animation: _run,
      child: widget.child,
      builder: (context, child) {
        final from = _from, to = _to;
        if (from == null || to == null || !_run.isAnimating) return child!;
        final t = Curves.easeInOut.transform(_run.value);
        final left = from.left - to.left;
        final top = from.top - to.top;
        final scaleX = from.width / to.width;
        final scaleY = from.height / to.height;
        return Transform(
          alignment: Alignment.topLeft,
          transform: Matrix4.identity()
            ..translateByDouble(left * (1 - t), top * (1 - t), 0, 1)
            ..scaleByDouble(
              scaleX + (1 - scaleX) * t,
              scaleY + (1 - scaleY) * t,
              1,
              1,
            ),
          child: child,
        );
      },
    );
  }
}

import "package:material_ui/material_ui.dart";

/// [child] sliding open along [axis], or shut to nothing.
class Reveal extends StatelessWidget {
  const Reveal({
    required this.open,
    required this.axis,
    required this.child,
    super.key,
  });

  final bool open;
  final Axis axis;
  final Widget child;

  static const Duration duration = Duration(milliseconds: 160);

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(end: open ? 1 : 0),
    duration: MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : duration,
    curve: Curves.easeOut,
    child: child,
    builder: (context, shown, child) => shown == 0
        ? const SizedBox.shrink()
        : ClipRect(
            child: Align(
              alignment: Alignment.topLeft,
              widthFactor: axis == Axis.horizontal ? shown : null,
              heightFactor: axis == Axis.vertical ? shown : null,
              child: child,
            ),
          ),
  );
}

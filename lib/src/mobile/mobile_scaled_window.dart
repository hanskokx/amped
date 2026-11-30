import "package:amped_classic_skin/amped_classic_skin.dart";
import "package:material_ui/material_ui.dart";

/// A classic window drawn at its skin size and scaled up to the screen.
class ScaledSkinWindow extends StatelessWidget {
  const ScaledSkinWindow({
    required this.size,
    required this.scale,
    required this.child,
    this.shape,
    super.key,
  });

  final Size size;
  final double scale;
  final Widget child;

  /// What the skin cuts the window to, in skin pixels: outside it nothing is
  /// drawn or touched, and what is behind the window shows. Null leaves the
  /// whole rectangle.
  final Path? shape;

  @override
  Widget build(BuildContext context) {
    return SizedBox.fromSize(
      size: size * scale,
      // The sprites are scaled as they are drawn, not as a picture of the
      // window: one scrolled partly off the screen loses pieces of such a
      // picture.
      child: Transform.scale(
        scale: scale,
        alignment: Alignment.topLeft,
        child: OverflowBox(
          alignment: Alignment.topLeft,
          minWidth: size.width,
          maxWidth: size.width,
          minHeight: size.height,
          maxHeight: size.height,
          child: ClipRect(
            child: ClipPath(
              clipper: _ShapeClipper(shape),
              clipBehavior: shape == null ? Clip.none : Clip.antiAlias,
              child: SkinButtonScope(child: child),
            ),
          ),
        ),
      ),
    );
  }
}

class _ShapeClipper extends CustomClipper<Path> {
  const _ShapeClipper(this.shape);

  final Path? shape;

  @override
  Path getClip(Size size) => shape ?? (Path()..addRect(Offset.zero & size));

  @override
  bool shouldReclip(_ShapeClipper oldClipper) => oldClipper.shape != shape;
}

import "package:amped_classic_skin/amped_classic_skin.dart";
import "package:material_ui/material_ui.dart";

/// A classic window drawn at its skin size and scaled up to the screen.
class ScaledSkinWindow extends StatelessWidget {
  const ScaledSkinWindow({
    required this.size,
    required this.scale,
    required this.child,
    super.key,
  });

  final Size size;
  final double scale;
  final Widget child;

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
          child: ClipRect(child: SkinButtonScope(child: child)),
        ),
      ),
    );
  }
}

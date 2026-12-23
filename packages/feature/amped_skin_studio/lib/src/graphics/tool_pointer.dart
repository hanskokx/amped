import "package:amped_theme/amped_theme.dart";
import "package:material_ui/material_ui.dart";

import "paint_state.dart";

/// The pointer over a picture, as its tool has it: a crosshair, the pixel
/// under it outlined for the tools that change one, and the tool's picture
/// beside it where the crosshair alone would not say which tool it is.
class ToolPointer extends StatelessWidget {
  const ToolPointer({
    required this.tool,
    required this.at,
    required this.pixel,
    required this.pixelSize,
    required this.onHover,
    required this.child,
    this.brushSize = 1,
    this.brushRound = false,
    this.brushHardness = 1,
    super.key,
  });

  final PaintTool tool;

  /// Where the pointer is on [child]; null when it is elsewhere.
  final Offset? at;

  /// The top left of the pixel under the pointer.
  final Offset? pixel;
  final double pixelSize;

  /// The brush, outlined where it would paint.
  final int brushSize;
  final bool brushRound;
  final double brushHardness;
  final ValueChanged<Offset?> onHover;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final icon = switch (tool) {
      PaintTool.eraser => Icons.auto_fix_normal,
      PaintTool.fill => Icons.format_color_fill,
      PaintTool.picker => Icons.colorize,
      PaintTool.hotspot => Icons.my_location,
      PaintTool.gradient => Icons.gradient,
      PaintTool.wand => Icons.auto_fix_high,
      PaintTool.lasso => Icons.gesture,
      PaintTool.pencil => Icons.edit,
      _ => null,
    };
    final outlined = switch (tool) {
      PaintTool.pencil || PaintTool.eraser || PaintTool.line => true,
      _ => false,
    };
    final at = this.at;
    final pixel = this.pixel;
    return MouseRegion(
      cursor: switch (tool) {
        PaintTool.move => SystemMouseCursors.move,
        PaintTool.direct => SystemMouseCursors.basic,
        _ => SystemMouseCursors.precise,
      },
      onHover: (event) => onHover(event.localPosition),
      onExit: (_) => onHover(null),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          child,
          if (outlined && pixel != null)
            Positioned(
              left: pixel.dx - (brushSize ~/ 2) * pixelSize,
              top: pixel.dy - (brushSize ~/ 2) * pixelSize,
              width: brushSize * pixelSize,
              height: brushSize * pixelSize,
              child: IgnorePointer(
                child: BrushOutline(
                  round: brushRound && brushSize > 1,
                  hardness: brushSize > 1 ? brushHardness : 1,
                ),
              ),
            ),
          if (icon != null && at != null)
            Positioned(
              left: at.dx + 10,
              top: at.dy + 8,
              child: IgnorePointer(
                child: Icon(
                  icon,
                  size: 14,
                  color: AmpedColors.text,
                  shadows: const [Shadow(blurRadius: 3)],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// The edge of a brush, and inside it how far the brush paints at full
/// strength.
class BrushOutline extends StatelessWidget {
  const BrushOutline({required this.round, required this.hardness, super.key});

  final bool round;
  final double hardness;

  @override
  Widget build(BuildContext context) {
    final shape = round ? BoxShape.circle : BoxShape.rectangle;
    return DecoratedBox(
      decoration: BoxDecoration(
        shape: shape,
        border: Border.all(color: AmpedColors.accentSoft),
      ),
      child: hardness < 1
          ? FractionallySizedBox(
              widthFactor: hardness,
              heightFactor: hardness,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  shape: shape,
                  border: Border.all(
                    color: AmpedColors.accentSoft.withValues(alpha: 0.5),
                  ),
                ),
              ),
            )
          : null,
    );
  }
}

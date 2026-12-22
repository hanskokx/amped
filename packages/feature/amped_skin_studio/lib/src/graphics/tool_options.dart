import "package:amped_theme/amped_theme.dart";
import "package:material_ui/material_ui.dart";

import "../generated/skin_studio_localizations.dart";
import "paint_state.dart";

/// What can be set about the tool in hand, along [axis]: the brush's size and
/// shape, how close a color must be to be taken, and filled shapes.
class ToolOptions extends StatelessWidget {
  const ToolOptions({
    required this.paint,
    required this.tool,
    required this.axis,
    super.key,
  });

  final PaintState paint;
  final PaintTool tool;
  final Axis axis;

  @override
  Widget build(BuildContext context) {
    final l10n = SkinStudioLocalizations.of(context);
    final brush = switch (tool) {
      PaintTool.pencil ||
      PaintTool.eraser ||
      PaintTool.line ||
      PaintTool.rectangle => true,
      _ => false,
    };
    final matches = tool == PaintTool.fill || tool == PaintTool.wand;
    return Flex(
      direction: axis,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (brush) ...[
          _Stepper(
            axis: axis,
            value: l10n.skinStudioBrushSize(paint.brushSize),
            less: l10n.skinStudioSmallerBrush,
            more: l10n.skinStudioLargerBrush,
            onLess: paint.brushSize > 1 ? () => paint.brushSize-- : null,
            onMore: paint.brushSize < PaintState.maxBrush
                ? () => paint.brushSize++
                : null,
          ),
          IconButton(
            tooltip: l10n.skinStudioRoundBrush,
            isSelected: paint.brushRound,
            icon: Icon(
              paint.brushRound ? Icons.circle : Icons.square,
              size: 14,
            ),
            onPressed: () => paint.brushRound = !paint.brushRound,
          ),
        ],
        if (matches) ...[
          _Stepper(
            axis: axis,
            value: l10n.skinStudioTolerance(paint.tolerance),
            less: l10n.skinStudioLessTolerance,
            more: l10n.skinStudioMoreTolerance,
            onLess: paint.tolerance > 0 ? () => paint.tolerance -= 8 : null,
            onMore: paint.tolerance < 255 ? () => paint.tolerance += 8 : null,
          ),
          IconButton(
            tooltip: l10n.skinStudioContiguous,
            isSelected: paint.contiguous,
            icon: const Icon(Icons.link, size: 18),
            onPressed: () => paint.contiguous = !paint.contiguous,
          ),
        ],
        if (tool == PaintTool.rectangle)
          IconButton(
            tooltip: l10n.skinStudioFilledShapes,
            isSelected: paint.filled,
            icon: const Icon(Icons.format_color_fill, size: 18),
            onPressed: () => paint.filled = !paint.filled,
          ),
      ],
    );
  }
}

/// A number with a button to each side that changes it.
class _Stepper extends StatelessWidget {
  const _Stepper({
    required this.axis,
    required this.value,
    required this.less,
    required this.more,
    required this.onLess,
    required this.onMore,
  });

  final Axis axis;
  final String value;
  final String less;
  final String more;
  final VoidCallback? onLess;
  final VoidCallback? onMore;

  @override
  Widget build(BuildContext context) => Flex(
    direction: axis,
    mainAxisSize: MainAxisSize.min,
    children: [
      IconButton(
        tooltip: less,
        visualDensity: VisualDensity.compact,
        icon: const Icon(Icons.remove, size: 14),
        onPressed: onLess,
      ),
      Text(value, style: AmpedText.rem(0.8, color: AmpedColors.muted)),
      IconButton(
        tooltip: more,
        visualDensity: VisualDensity.compact,
        icon: const Icon(Icons.add, size: 14),
        onPressed: onMore,
      ),
    ],
  );
}

import "package:amped_platform_ui/amped_platform_ui.dart";
import "package:amped_theme/amped_theme.dart";
import "package:material_ui/material_ui.dart";

import "../generated/skin_studio_localizations.dart";
import "layer_art.dart";
import "paint_state.dart";

/// What can be set about the tool in hand, along [axis]: the brush's size and
/// shape, how close a color must be to be taken, and filled shapes.
class ToolOptions extends StatelessWidget {
  const ToolOptions({
    required this.paint,
    required this.tool,
    required this.axis,
    this.leading,
    this.art,
    this.vertex,
    this.onRound,
    this.path,
    super.key,
  });

  /// What goes before the options, when the tool has any.
  final Widget? leading;

  final PaintState paint;
  final PaintTool tool;
  final Axis axis;

  /// What the active layer is drawn from, for the tools that change it.
  final LayerArt? art;

  /// The corner picked, whose rounding is changed alone.
  final int? vertex;

  /// What the pen's path can be made into; null while there is none.
  final ({
    VoidCallback select,
    VoidCallback fill,
    VoidCallback stroke,
    VoidCallback? mask,
  })?
  path;

  /// Told how much further to round.
  final ValueChanged<double>? onRound;

  @override
  Widget build(BuildContext context) {
    final l10n = SkinStudioLocalizations.of(context);
    final picked = tool.arranges ? art : null;
    final gradient = tool == PaintTool.gradient || picked is GradientArt;
    final shape = picked is ShapeArt ? picked : null;
    final brush = switch (tool) {
      PaintTool.pencil ||
      PaintTool.brush ||
      PaintTool.eraser ||
      PaintTool.line ||
      PaintTool.rectangle => true,
      _ => false,
    };
    final matches = tool == PaintTool.fill || tool == PaintTool.wand;
    final options = <Widget>[
      if (brush || shape != null) ...[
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
        // The brush is always round.
        if (tool != PaintTool.brush)
          PlatformIconButton(
            tooltip: l10n.skinStudioRoundBrush,
            isSelected: paint.brushRound,
            icon: PlatformGlyph(
              paint.brushRound ? Icons.circle : Icons.square,
              size: 14,
            ),
            onPressed: () => paint.brushRound = !paint.brushRound,
          ),
      ],
      // Outlines are shapes, not strokes of the brush, so they stay hard. So
      // does a brush of one pixel.
      if (brush && tool != PaintTool.rectangle)
        _Stepper(
          axis: axis,
          value: l10n.skinStudioHardness(paint.brushHardness),
          less: l10n.skinStudioSofterBrush,
          more: l10n.skinStudioHarderBrush,
          onLess: paint.brushSize > 1 && paint.brushHardness > 0
              ? () => paint.brushHardness -= 25
              : null,
          onMore: paint.brushSize > 1 && paint.brushHardness < 100
              ? () => paint.brushHardness += 25
              : null,
        ),
      if (brush && tool != PaintTool.rectangle)
        for (final (on, label, turn, toggle) in [
          (
            paint.mirrorX,
            l10n.skinStudioMirrorX,
            0,
            () => paint.mirrorX = !paint.mirrorX,
          ),
          (
            paint.mirrorY,
            l10n.skinStudioMirrorY,
            1,
            () => paint.mirrorY = !paint.mirrorY,
          ),
        ])
          PlatformIconButton(
            tooltip: label,
            isSelected: on,
            icon: RotatedBox(
              quarterTurns: turn,
              child: const PlatformGlyph(Icons.flip, size: 18),
            ),
            onPressed: toggle,
          ),
      if (tool == PaintTool.pen) ...[
        // How wide a stroke along the path is.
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
        if (path case final path?)
          for (final (label, icon, run) in [
            (l10n.skinStudioPathSelect, Icons.highlight_alt, path.select),
            (l10n.skinStudioPathFill, Icons.format_color_fill, path.fill),
            (l10n.skinStudioPathStroke, Icons.border_color, path.stroke),
            (l10n.skinStudioPathMask, Icons.filter_b_and_w, path.mask),
          ])
            PlatformIconButton(
              tooltip: label,
              icon: PlatformGlyph(icon, size: 18),
              onPressed: run,
            ),
      ],
      if (tool.selects || tool == PaintTool.pen)
        _Stepper(
          axis: axis,
          value: l10n.skinStudioFeatherAmount(paint.feather),
          less: l10n.skinStudioLessFeather,
          more: l10n.skinStudioMoreFeather,
          onLess: paint.feather > 0 ? () => paint.feather -= 1 : null,
          onMore: paint.feather < PaintState.maxFeather
              ? () => paint.feather += 1
              : null,
        ),
      if (matches) ...[
        _Stepper(
          axis: axis,
          value: l10n.skinStudioTolerance(paint.tolerance),
          less: l10n.skinStudioLessTolerance,
          more: l10n.skinStudioMoreTolerance,
          onLess: paint.tolerance > 0 ? () => paint.tolerance -= 8 : null,
          onMore: paint.tolerance < 255 ? () => paint.tolerance += 8 : null,
        ),
        PlatformIconButton(
          tooltip: l10n.skinStudioContiguous,
          isSelected: paint.contiguous,
          icon: const PlatformGlyph(Icons.link, size: 18),
          onPressed: () => paint.contiguous = !paint.contiguous,
        ),
      ],
      if (tool == PaintTool.rectangle || shape != null)
        PlatformIconButton(
          tooltip: l10n.skinStudioFilledShapes,
          isSelected: paint.filled,
          icon: const PlatformGlyph(Icons.format_color_fill, size: 18),
          onPressed: () => paint.filled = !paint.filled,
        ),
      if (shape != null && shape.roundable)
        _Stepper(
          axis: axis,
          value: l10n.skinStudioCornerRadius(
            shape.radii[tool == PaintTool.direct ? vertex ?? 0 : 0].round(),
          ),
          less: l10n.skinStudioLessRounded,
          more: l10n.skinStudioMoreRounded,
          onLess: () => onRound?.call(-1),
          onMore: () => onRound?.call(1),
        ),
      if (gradient)
        PlatformIconButton(
          tooltip: l10n.skinStudioRadialGradient,
          isSelected: paint.radial,
          icon: const PlatformGlyph(Icons.blur_circular, size: 18),
          onPressed: () => paint.radial = !paint.radial,
        ),
    ];
    return Flex(
      direction: axis,
      mainAxisSize: MainAxisSize.min,
      children: [if (options.isNotEmpty) ?leading, ...options],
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
      PlatformIconButton(
        tooltip: less,
        visualDensity: VisualDensity.compact,
        icon: const PlatformGlyph(Icons.remove, size: 14),
        onPressed: onLess,
      ),
      Text(value, style: AmpedText.rem(0.8, color: context.amped.muted)),
      PlatformIconButton(
        tooltip: more,
        visualDensity: VisualDensity.compact,
        icon: const PlatformGlyph(Icons.add, size: 14),
        onPressed: onMore,
      ),
    ],
  );
}

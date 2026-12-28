import "package:amped_platform_ui/amped_platform_ui.dart";
import "package:amped_shared_ui/design.dart" hide StudioPanel;
import "package:amped_theme/amped_theme.dart";
import "package:flutter/services.dart";
import "package:material_ui/material_ui.dart";

import "../generated/skin_studio_localizations.dart";

/// A canvas size asked for: how large, and which of nine places the picture
/// stays at, by column and row from 0 to 2.
typedef CanvasSize = ({int width, int height, int column, int row});

/// The widest or tallest a canvas can be made.
const int maxCanvasSide = 4096;

/// Asks for the size of a picture, [width] by [height] to start with. With
/// [anchored], also where the picture there is stays. Null when dropped.
Future<CanvasSize?> askCanvasSize(
  BuildContext context, {
  required int width,
  required int height,
  bool anchored = true,
}) {
  // The dialog is above what the studio's words are looked up in.
  final l10n = SkinStudioLocalizations.of(context);
  return showGeneralDialog<CanvasSize>(
    context: context,
    barrierColor: const Color(0x66000000),
    transitionDuration: Duration.zero,
    pageBuilder: (context, _, _) => StudioBrightness(
      child: _CanvasSizeDialog(
        l10n: l10n,
        width: width,
        height: height,
        anchored: anchored,
      ),
    ),
  );
}

class _CanvasSizeDialog extends StatefulWidget {
  const _CanvasSizeDialog({
    required this.l10n,
    required this.width,
    required this.height,
    required this.anchored,
  });

  final SkinStudioLocalizations l10n;
  final int width;
  final int height;
  final bool anchored;

  @override
  State<_CanvasSizeDialog> createState() => _CanvasSizeDialogState();
}

class _CanvasSizeDialogState extends State<_CanvasSizeDialog> {
  late final _width = TextEditingController(text: "${widget.width}");
  late final _height = TextEditingController(text: "${widget.height}");
  int _column = 0;
  int _row = 0;

  @override
  void dispose() {
    _width.dispose();
    _height.dispose();
    super.dispose();
  }

  static int? _side(TextEditingController field) {
    final side = int.tryParse(field.text);
    return side == null || side < 1 || side > maxCanvasSide ? null : side;
  }

  void _apply() {
    final width = _side(_width), height = _side(_height);
    if (width == null || height == null) return;
    Navigator.of(context).pop<CanvasSize>(
      (width: width, height: height, column: _column, row: _row),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = widget.l10n;
    final theme = Theme.of(context);
    final rows = [
      l10n.skinStudioAnchorTop,
      l10n.skinStudioAnchorMiddle,
      l10n.skinStudioAnchorBottom,
    ];
    final columns = [
      l10n.skinStudioAnchorLeft,
      l10n.skinStudioAnchorCenter,
      l10n.skinStudioAnchorRight,
    ];
    return Center(
      child: PlatformMaterial(
        elevation: 8,
        borderRadius: BorderRadius.circular(8),
        color: theme.colorScheme.surfaceContainerHighest,
        child: SizedBox(
          width: 280,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 8,
              children: [
                Text(
                  l10n.skinStudioCanvasSize,
                  style: theme.textTheme.titleSmall,
                ),
                Row(
                  spacing: 8,
                  children: [
                    for (final (key, field, label) in [
                      ("canvas-width", _width, l10n.skinStudioCanvasWidth),
                      ("canvas-height", _height, l10n.skinStudioCanvasHeight),
                    ])
                      Expanded(
                        child: PlatformTextField(
                          key: ValueKey(key),
                          controller: field,
                          autofocus: field == _width,
                          keyboardType: TextInputType.number,
                          inputFormatters: [
                            FilteringTextInputFormatter.digitsOnly,
                          ],
                          decoration: InputDecoration(labelText: label),
                          onSubmitted: (_) => _apply(),
                        ),
                      ),
                  ],
                ),
                if (widget.anchored)
                  Center(
                    child: Column(
                      children: [
                        for (var row = 0; row < 3; row++)
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              for (var column = 0; column < 3; column++)
                                PlatformIconButton(
                                  tooltip: l10n.skinStudioAnchor(
                                    rows[row],
                                    columns[column],
                                  ),
                                  isSelected: row == _row && column == _column,
                                  icon: const PlatformGlyph(
                                    Icons.crop_square,
                                    size: 16,
                                  ),
                                  selectedIcon: const PlatformGlyph(
                                    Icons.square,
                                    size: 16,
                                  ),
                                  onPressed: () => setState(() {
                                    _row = row;
                                    _column = column;
                                  }),
                                ),
                            ],
                          ),
                      ],
                    ),
                  ),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  spacing: 8,
                  children: [
                    StudioButton(
                      label: l10n.skinStudioCancel,
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                    StudioButton(
                      label: l10n.skinStudioApply,
                      onPressed: _apply,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

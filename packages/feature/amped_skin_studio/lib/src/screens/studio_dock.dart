import "package:amped_studio_ui/amped_studio_ui.dart";
import "package:amped_theme/amped_theme.dart";
import "package:material_ui/material_ui.dart";

import "../generated/skin_studio_localizations.dart";
import "../graphics/tool_rail.dart";

/// The panels of the dock at the right.
enum DockPanel { color, layers, window, reference, outline, debugger, cursors }

/// The dock: one panel at a time, picked by the icons at the window's edge,
/// and resized by the bar at its left.
class StudioDock extends StatelessWidget {
  const StudioDock({
    required this.panels,
    required this.shown,
    required this.width,
    required this.body,
    required this.onToggle,
    required this.onResize,
    super.key,
  });

  /// The panels that apply to the file and the kind of skin.
  final List<DockPanel> panels;
  final DockPanel? shown;
  final double width;

  /// What is in the shown panel; null when none is.
  final Widget? body;
  final ValueChanged<DockPanel> onToggle;

  /// Told how much wider the panel is to be.
  final ValueChanged<double> onResize;

  @override
  Widget build(BuildContext context) {
    final l10n = SkinStudioLocalizations.of(context);
    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (body != null) ...[
          SplitBar(
            axis: Axis.horizontal,
            semanticLabel: l10n.skinStudioResizePanel,
            thickness: 5,
            onDrag: (delta) => onResize(-delta),
            onNudge: (by) => onResize(-20.0 * by),
            builder: (context, lit) => ColoredBox(
              color: lit ? AmpedColors.accentSoft : AmpedColors.line,
            ),
          ),
          SizedBox(width: width, child: body),
        ],
        const VerticalDivider(width: 1),
        Padding(
          padding: const EdgeInsets.all(4),
          child: Align(
            alignment: Alignment.topCenter,
            child: SingleChildScrollView(
              child: ToolRail<DockPanel>(
                atEnd: true,
                selected: shown,
                onSelected: onToggle,
                tools: [
                  for (final panel in panels)
                    RailTool(
                      value: panel,
                      icon: switch (panel) {
                        DockPanel.color => Icons.palette_outlined,
                        DockPanel.layers => Icons.layers_outlined,
                        DockPanel.window => Icons.web_asset,
                        DockPanel.reference => Icons.menu_book_outlined,
                        DockPanel.outline => Icons.segment,
                        DockPanel.debugger => Icons.bug_report_outlined,
                        DockPanel.cursors => Icons.mouse_outlined,
                      },
                      label: switch (panel) {
                        DockPanel.color => l10n.skinStudioColor,
                        DockPanel.layers => l10n.skinStudioLayers,
                        DockPanel.window => l10n.skinStudioShowWindow,
                        DockPanel.reference => l10n.skinStudioReference,
                        DockPanel.outline => l10n.skinStudioOutline,
                        DockPanel.debugger => l10n.skinStudioDebugger,
                        DockPanel.cursors => l10n.skinStudioCursors,
                      },
                    ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

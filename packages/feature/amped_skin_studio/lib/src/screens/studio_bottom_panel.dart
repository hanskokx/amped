import "package:amped_platform_ui/amped_platform_ui.dart";
import "package:amped_shared_ui/design.dart";
import "package:amped_theme/amped_theme.dart";
import "package:material_ui/material_ui.dart";

import "../generated/skin_studio_localizations.dart";
import "reveal.dart";

/// One tab of the [StudioBottomPanel].
class BottomTab {
  const BottomTab({required this.label, required this.body, this.actions});

  final String label;
  final Widget body;

  /// What is across from the tabs while this one is shown.
  final List<Widget>? actions;
}

/// The panel under the editor: a strip of tabs and the body of one of them,
/// which can be resized, or collapsed to the strip.
class StudioBottomPanel extends StatelessWidget {
  const StudioBottomPanel({
    required this.tabs,
    required this.selected,
    required this.open,
    required this.height,
    required this.onSelect,
    required this.onToggle,
    required this.onResize,
    super.key,
  });

  final List<BottomTab> tabs;
  final int selected;
  final bool open;
  final double height;
  final ValueChanged<int> onSelect;
  final VoidCallback onToggle;

  /// Told how much taller the panel is to be.
  final ValueChanged<double> onResize;

  @override
  Widget build(BuildContext context) {
    final l10n = SkinStudioLocalizations.of(context);
    final shown = tabs[selected.clamp(0, tabs.length - 1)];
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (open)
          SplitBar(
            axis: Axis.vertical,
            semanticLabel: l10n.skinStudioResizePanel,
            thickness: 5,
            onDrag: (delta) => onResize(-delta),
            onNudge: (by) => onResize(-20.0 * by),
            builder: (context, lit) => ColoredBox(
              color: lit ? context.amped.accentSoft : context.amped.line,
            ),
          )
        else
          const PlatformDivider(height: 1),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
          child: Row(
            spacing: 6,
            children: [
              Expanded(
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: StudioTabs(
                    labels: [for (final tab in tabs) tab.label],
                    selected: open ? tabs.indexOf(shown) : null,
                    onSelected: onSelect,
                  ),
                ),
              ),
              if (open) ...?shown.actions,
              PlatformIconButton(
                tooltip: open
                    ? l10n.skinStudioCollapsePanel
                    : l10n.skinStudioExpandPanel,
                icon: PlatformGlyph(
                  open ? Icons.expand_more : Icons.expand_less,
                  size: 18,
                ),
                visualDensity: VisualDensity.compact,
                onPressed: onToggle,
              ),
            ],
          ),
        ),
        Reveal(
          open: open,
          axis: Axis.vertical,
          child: SizedBox(height: height, child: shown.body),
        ),
      ],
    );
  }
}

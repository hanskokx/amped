import "package:amped_studio_ui/amped_studio_ui.dart";
import "package:amped_theme/amped_theme.dart";
import "package:material_ui/material_ui.dart";

/// One tool a [ToolRail] offers.
class RailTool<T> {
  const RailTool({
    required this.value,
    required this.icon,
    required this.label,
  });

  final T value;
  final IconData icon;
  final String label;
}

/// The buttons that pick a tool, one of them lit, along [axis]. It is as
/// large as its buttons, so that whatever holds it can put it anywhere.
class ToolRail<T> extends StatelessWidget {
  const ToolRail({
    required this.tools,
    required this.selected,
    required this.onSelected,
    this.axis = Axis.vertical,
    this.atEnd = false,
    this.footer,
    super.key,
  });

  final List<RailTool<T>> tools;
  final T? selected;
  final ValueChanged<T> onSelected;
  final Axis axis;

  /// Whether the rail is at the right edge, so that labels slide out leftward.
  final bool atEnd;

  /// Shown after the tools, such as the current color.
  final Widget? footer;

  @override
  Widget build(BuildContext context) {
    return Flex(
      direction: axis,
      mainAxisSize: MainAxisSize.min,
      spacing: 2,
      children: [
        for (final tool in tools)
          ToolButton(
            label: tool.label,
            lit: tool.value == selected,
            atEnd: atEnd,
            iconWidget: Icon(tool.icon, size: 18, color: AmpedColors.text),
            onPressed: () => onSelected(tool.value),
          ),
        ?footer,
      ],
    );
  }
}

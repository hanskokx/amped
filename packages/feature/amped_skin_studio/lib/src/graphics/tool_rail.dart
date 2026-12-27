import "package:amped_platform_ui/amped_platform_ui.dart";
import "package:amped_shared_ui/design.dart";
import "package:amped_theme/amped_theme.dart";
import "package:material_ui/material_ui.dart";

/// One tool a [ToolRail] offers.
class RailTool<T> {
  const RailTool({
    required this.value,
    required this.icon,
    required this.label,
    this.onHold,
    this.startsGroup = false,
    this.picture,
    this.shortcut,
  });

  final T value;
  final IconData icon;
  final String label;

  /// Shown in place of [icon].
  final Widget? picture;

  /// The key that picks it, for the label to say.
  final String? shortcut;

  /// Whether it is set apart from the tools before it.
  final bool startsGroup;

  /// Opens the other tools of this one's group, at the place given.
  final ValueChanged<Offset>? onHold;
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
        for (final tool in tools) ...[
          if (tool.startsGroup)
            Container(
              width: axis == Axis.vertical ? 22 : 1,
              height: axis == Axis.vertical ? 1 : 22,
              margin: const EdgeInsets.all(2),
              color: context.amped.overlayLine,
            ),
          Builder(
            builder: (context) => ToolButton(
              label: tool.label,
              lit: tool.value == selected,
              atEnd: atEnd,
              iconWidget:
                  tool.picture ??
                  PlatformGlyph(tool.icon, size: 18, color: context.amped.text),
              shortcut: tool.shortcut,
              onPressed: () => onSelected(tool.value),
              onHold: tool.onHold == null
                  ? null
                  : () {
                      final box = context.findRenderObject()! as RenderBox;
                      tool.onHold!(
                        box.localToGlobal(Offset(box.size.width, 0)),
                      );
                    },
            ),
          ),
        ],
        ?footer,
      ],
    );
  }
}

import "package:fluent_ui/fluent_ui.dart" as fluent;
import "package:liquid_glass_widgets/liquid_glass_widgets.dart";
import "package:material_ui/material_ui.dart";

import "icons.dart";
import "platform_look.dart";

/// A button with a menu of choices, one of them checked.
class PlatformMenuButton<T> extends StatelessWidget {
  const PlatformMenuButton({
    required this.values,
    required this.label,
    required this.selected,
    required this.onSelected,
    required this.icon,
    required this.tooltip,
    this.trigger,
    super.key,
  });

  final List<T> values;
  final String Function(T value) label;
  final T selected;
  final ValueChanged<T> onSelected;
  final IconData icon;
  final String tooltip;

  /// The button, if a plain icon button won't do. It calls the callback to
  /// open the menu.
  final Widget Function(BuildContext context, VoidCallback open)? trigger;

  @override
  Widget build(BuildContext context) {
    final look = PlatformLookScope.of(context);
    final button =
        trigger ??
        (BuildContext context, VoidCallback open) => IconButton(
          tooltip: tooltip,
          onPressed: open,
          icon: Icon(platformIconFor(icon, look)),
        );
    return switch (look) {
      PlatformLook.drawnGlass => GlassMenu(
        menuWidth: 270,
        menuBorderRadius: 18,
        itemBorderRadius: 12,
        triggerBuilder: button,
        items: [
          for (final value in values)
            GlassMenuItem(
              title: label(value),
              isSelected: value == selected,
              trailing: _Check(checked: value == selected),
              onTap: () => onSelected(value),
            ),
        ],
      ),
      PlatformLook.fluent => fluent.DropDownButton(
        buttonBuilder: (context, open) => button(context, open ?? () {}),
        items: [
          for (final value in values)
            fluent.MenuFlyoutItem(
              leading: _Check(checked: value == selected),
              text: Text(label(value)),
              onPressed: () => onSelected(value),
            ),
        ],
      ),
      PlatformLook.amped || PlatformLook.material || PlatformLook.yaru =>
        trigger == null
            ? PopupMenuButton<T>(
                tooltip: tooltip,
                icon: Icon(platformIconFor(icon, look)),
                // Below the button, as a drop-down: the check mark says what
                // is selected.
                position: PopupMenuPosition.under,
                onSelected: onSelected,
                itemBuilder: (context) => [
                  for (final value in values)
                    PopupMenuItem<T>(
                      value: value,
                      child: Row(
                        spacing: 8,
                        children: [
                          _Check(checked: value == selected),
                          Text(label(value)),
                        ],
                      ),
                    ),
                ],
              )
            : MenuAnchor(
                alignmentOffset: const Offset(0, -8),
                menuChildren: [
                  for (final value in values)
                    MenuItemButton(
                      leadingIcon: _Check(checked: value == selected),
                      onPressed: () => onSelected(value),
                      child: Text(label(value)),
                    ),
                ],
                builder: (context, controller, _) => trigger!(
                  context,
                  () => controller.isOpen
                      ? controller.close()
                      : controller.open(),
                ),
              ),
    };
  }
}

/// The mark beside the chosen value, or the room it would take.
class _Check extends StatelessWidget {
  const _Check({required this.checked});

  final bool checked;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 24,
    child: checked ? const Icon(Icons.check, size: 18) : null,
  );
}

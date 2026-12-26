import "package:fluent_ui/fluent_ui.dart" as fluent;
import "package:liquid_glass_widgets/liquid_glass_widgets.dart";
import "package:material_ui/material_ui.dart";

import "icons.dart";
import "platform_look.dart";

/// A button with a menu of actions, which the look's theme draws. It takes what
/// [PopupMenuButton] takes, of what the app uses.
class PlatformPopupMenuButton<T> extends StatelessWidget {
  const PlatformPopupMenuButton({
    required this.itemBuilder,
    this.onSelected,
    this.tooltip,
    this.icon,
    this.child,
    this.enabled = true,
    this.padding = const EdgeInsets.all(8),
    this.position,
    this.offset = Offset.zero,
    this.constraints,
    this.color,
    this.elevation,
    this.shape,
    this.borderRadius,
    super.key,
  });

  final PopupMenuItemBuilder<T> itemBuilder;
  final PopupMenuItemSelected<T>? onSelected;
  final String? tooltip;
  final Widget? icon;
  final Widget? child;
  final bool enabled;
  final EdgeInsetsGeometry padding;
  final PopupMenuPosition? position;
  final Offset offset;
  final BoxConstraints? constraints;
  final Color? color;
  final double? elevation;
  final ShapeBorder? shape;
  final BorderRadius? borderRadius;

  @override
  Widget build(BuildContext context) => PopupMenuButton<T>(
    itemBuilder: itemBuilder,
    onSelected: onSelected,
    tooltip: tooltip,
    icon: icon,
    enabled: enabled,
    padding: padding,
    position: position,
    offset: offset,
    constraints: constraints,
    color: color,
    elevation: elevation,
    shape: shape,
    borderRadius: borderRadius,
    child: child,
  );
}

/// One action of a [PlatformPopupMenuButton].
class PlatformPopupMenuItem<T> extends PopupMenuItem<T> {
  const PlatformPopupMenuItem({
    required super.child,
    super.value,
    super.height,
    super.key,
  });
}

/// A line between the actions of a [PlatformPopupMenuButton].
class PlatformPopupMenuDivider extends PopupMenuDivider {
  const PlatformPopupMenuDivider({super.key});
}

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

/// A button or other anchor with a menu of its own.
class PlatformMenuAnchor extends MenuAnchor {
  const PlatformMenuAnchor({
    required super.menuChildren,
    super.builder,
    super.controller,
    super.style,
    super.useRootOverlay,
    super.consumeOutsideTap,
    super.key,
  });
}

/// One action in a [PlatformMenuAnchor].
class PlatformMenuItemButton extends MenuItemButton {
  const PlatformMenuItemButton({
    required super.child,
    super.onPressed,
    super.style,
    super.leadingIcon,
    super.trailingIcon,
    super.key,
  });
}

/// A menu's label, held to the screen so a long one wraps.
class _MenuLabel extends StatelessWidget {
  const _MenuLabel(this.child);

  final Widget child;

  /// What the menu's tick and padding take.
  static const double _around = 112;

  @override
  Widget build(BuildContext context) => ConstrainedBox(
    constraints: BoxConstraints(
      maxWidth: MediaQuery.sizeOf(context).width - _around,
    ),
    child: child,
  );
}

/// A choice to tick in a [PlatformMenuAnchor].
class PlatformCheckboxMenuButton extends StatelessWidget {
  const PlatformCheckboxMenuButton({
    required this.value,
    required this.onChanged,
    required this.child,
    this.closeOnActivate = true,
    super.key,
  });

  final bool? value;
  final ValueChanged<bool?>? onChanged;
  final Widget child;
  final bool closeOnActivate;

  @override
  Widget build(BuildContext context) => CheckboxMenuButton(
    value: value,
    onChanged: onChanged,
    closeOnActivate: closeOnActivate,
    child: _MenuLabel(child),
  );
}

/// One choice of several in a [PlatformMenuAnchor].
class PlatformRadioMenuButton<T> extends StatelessWidget {
  const PlatformRadioMenuButton({
    required this.value,
    required this.groupValue,
    required this.onChanged,
    required this.child,
    this.closeOnActivate = true,
    super.key,
  });

  final T value;
  final T? groupValue;
  final ValueChanged<T?>? onChanged;
  final Widget child;
  final bool closeOnActivate;

  @override
  Widget build(BuildContext context) => RadioMenuButton<T>(
    value: value,
    groupValue: groupValue,
    onChanged: onChanged,
    closeOnActivate: closeOnActivate,
    child: _MenuLabel(child),
  );
}

/// A menu of [items] at [position], as for a long press or a right click.
Future<T?> showPlatformMenu<T>({
  required BuildContext context,
  required RelativeRect position,
  required List<PopupMenuEntry<T>> items,
}) => showMenu<T>(context: context, position: position, items: items);

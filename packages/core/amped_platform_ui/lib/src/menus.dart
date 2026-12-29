import "dart:async";

import "package:cupertino_ui/cupertino_ui.dart" show CupertinoButton;
import "package:fluent_ui/fluent_ui.dart" as fluent;
import "package:liquid_glass_widgets/liquid_glass_widgets.dart";
import "package:material_ui/material_ui.dart";

import "glyph.dart";
import "icons.dart";
import "platform_look.dart";
import "rows.dart";

/// Whether [look] draws its own menus; the others' are Material's, in the
/// look's theme.
bool drawsOwnMenus(PlatformLook look) =>
    look == PlatformLook.drawnGlass || look == PlatformLook.fluent;

/// A button with a menu of actions. It takes what [PopupMenuButton] takes, of
/// what the app uses; Windows and Apple's looks draw their own menu, which
/// leaves out the Material colors and shapes.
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

  /// [context] is that of the button the menu hangs from.
  Future<void> _open(BuildContext context) async {
    final button = context.findRenderObject()! as RenderBox;
    final overlay =
        Navigator.of(context).overlay!.context.findRenderObject()! as RenderBox;
    final corner = button.localToGlobal(
      Offset(0, button.size.height) + offset,
      ancestor: overlay,
    );
    final chosen = await showPlatformMenu<T>(
      context: context,
      position: RelativeRect.fromLTRB(
        corner.dx,
        corner.dy,
        overlay.size.width - corner.dx - button.size.width,
        0,
      ),
      items: itemBuilder(context),
      constraints: constraints,
    );
    if (chosen != null && context.mounted) onSelected?.call(chosen);
  }

  @override
  Widget build(BuildContext context) {
    if (drawsOwnMenus(PlatformLookScope.of(context))) {
      return _MenuTrigger<T>(this);
    }
    return PopupMenuButton<T>(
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
}

/// The button of a menu the look draws itself.
class _MenuTrigger<T> extends StatelessWidget {
  const _MenuTrigger(this.menu);

  final PlatformPopupMenuButton<T> menu;

  @override
  Widget build(BuildContext context) {
    final open = menu.enabled ? () => unawaited(menu._open(context)) : null;
    final child = menu.child;
    if (child == null) {
      return IconButton(
        tooltip: menu.tooltip,
        padding: menu.padding,
        onPressed: open,
        icon: menu.icon ?? const PlatformGlyph(Icons.more_vert),
      );
    }
    final tapped = InkWell(
      onTap: open,
      borderRadius: menu.borderRadius,
      child: child,
    );
    final tip = menu.tooltip;
    return tip == null ? tapped : Tooltip(message: tip, child: tapped);
  }
}

/// One action of a [PlatformPopupMenuButton].
class PlatformPopupMenuItem<T> extends PopupMenuItem<T> {
  const PlatformPopupMenuItem({
    required super.child,
    super.value,
    super.height,
    super.enabled,
    super.onTap,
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

/// Leaves the Material menu with nothing to see, around a look's surface.
const MenuStyle bareMenuStyle = MenuStyle(
  backgroundColor: WidgetStatePropertyAll(Color(0x00000000)),
  surfaceTintColor: WidgetStatePropertyAll(Color(0x00000000)),
  shadowColor: WidgetStatePropertyAll(Color(0x00000000)),
  elevation: WidgetStatePropertyAll(0),
  side: WidgetStatePropertyAll(BorderSide.none),
  padding: WidgetStatePropertyAll(EdgeInsets.zero),
);

/// A button or other anchor with a menu of its own, on the look's own surface.
class PlatformMenuAnchor extends StatelessWidget {
  const PlatformMenuAnchor({
    required this.menuChildren,
    this.builder,
    this.controller,
    this.style,
    this.useRootOverlay = false,
    this.consumeOutsideTap = false,
    super.key,
  });

  final List<Widget> menuChildren;
  final MenuAnchorChildBuilder? builder;
  final MenuController? controller;
  final MenuStyle? style;
  final bool useRootOverlay;
  final bool consumeOutsideTap;

  @override
  Widget build(BuildContext context) {
    final look = PlatformLookScope.of(context);
    final own = drawsOwnMenus(look);
    return MenuAnchor(
      builder: builder,
      controller: controller,
      style: own ? bareMenuStyle.merge(style) : style,
      useRootOverlay: useRootOverlay,
      consumeOutsideTap: consumeOutsideTap,
      menuChildren: own && menuChildren.isNotEmpty
          ? [
              MenuSurface(
                look: look,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: menuChildren,
                ),
              ),
            ]
          : menuChildren,
    );
  }
}

/// The surface of a menu of Windows' or Apple's look: Acrylic or glass.
class MenuSurface extends StatelessWidget {
  const MenuSurface({super.key, required this.look, required this.child});

  final PlatformLook look;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    // For the Material rows a menu may hold.
    final rows = Material(type: MaterialType.transparency, child: child);
    return look == PlatformLook.fluent
        ? fluent.FlyoutContent(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: rows,
          )
        : GlassContainer(
            useOwnLayer: true,
            padding: const EdgeInsets.symmetric(vertical: 6),
            shape: const LiquidRoundedSuperellipse(borderRadius: 16),
            child: rows,
          );
  }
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
  BoxConstraints? constraints,
}) {
  final look = PlatformLookScope.of(context);
  if (!drawsOwnMenus(look)) {
    return showMenu<T>(
      context: context,
      position: position,
      items: items,
      constraints: constraints,
    );
  }
  final navigator = Navigator.of(context);
  return navigator.push(
    _MenuRoute<T>(
      look: look,
      position: position,
      items: items,
      constraints: constraints,
      themes: InheritedTheme.capture(from: context, to: navigator.context),
      dismiss: MaterialLocalizations.of(context).modalBarrierDismissLabel,
    ),
  );
}

/// A menu of Windows' or Apple's look, over the page.
class _MenuRoute<T> extends PopupRoute<T> {
  _MenuRoute({
    required this.look,
    required this.position,
    required this.items,
    required this.constraints,
    required this.themes,
    required this.dismiss,
  });

  final PlatformLook look;
  final RelativeRect position;
  final List<PopupMenuEntry<T>> items;
  final BoxConstraints? constraints;
  final CapturedThemes themes;
  final String dismiss;

  @override
  Color? get barrierColor => null;

  @override
  bool get barrierDismissible => true;

  @override
  String get barrierLabel => dismiss;

  @override
  Duration get transitionDuration => const Duration(milliseconds: 120);

  @override
  Widget buildPage(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
  ) => CustomSingleChildLayout(
    delegate: _MenuPlace(position),
    child: FadeTransition(
      opacity: animation,
      child: themes.wrap(
        PlatformLookScope(
          look: look,
          child: ConstrainedBox(
            constraints: constraints ?? const BoxConstraints(minWidth: 180),
            child: IntrinsicWidth(
              child: MenuSurface(
                look: look,
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (final item in items) _MenuEntry<T>(look, item),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

/// Puts a menu at [position], moved to stay on the screen.
class _MenuPlace extends SingleChildLayoutDelegate {
  const _MenuPlace(this.position);

  final RelativeRect position;

  static const double _margin = 8;

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) =>
      constraints.loosen().deflate(const EdgeInsets.all(_margin));

  @override
  Offset getPositionForChild(Size size, Size childSize) {
    // Past the right edge, the menu ends where its anchor does.
    var x = position.left;
    if (x + childSize.width > size.width - _margin) {
      x = size.width - position.right - childSize.width;
    }
    return Offset(
      x.clamp(_margin, size.width - childSize.width - _margin),
      position.top.clamp(_margin, size.height - childSize.height - _margin),
    );
  }

  @override
  bool shouldRelayout(_MenuPlace old) => old.position != position;
}

/// One entry of a menu: an action of the look's own, or a line.
class _MenuEntry<T> extends StatelessWidget {
  const _MenuEntry(this.look, this.entry);

  final PlatformLook look;
  final PopupMenuEntry<T> entry;

  @override
  Widget build(BuildContext context) {
    final entry = this.entry;
    if (entry is PopupMenuDivider) return const PlatformDivider(height: 9);
    if (entry is! PopupMenuItem<T>) return entry;
    final choose = entry.enabled
        ? () {
            Navigator.of(context).pop(entry.value);
            entry.onTap?.call();
          }
        : null;
    final child = entry.child ?? const SizedBox.shrink();
    final checked = entry is CheckedPopupMenuItem<T>
        ? _Check(checked: entry.checked)
        : null;
    if (look == PlatformLook.fluent) {
      return fluent.FlyoutListTile(
        text: child,
        icon: checked,
        onPressed: choose,
      );
    }
    final text = Theme.of(context).colorScheme.onSurface;
    return CupertinoButton(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      minimumSize: Size(0, platformTouch ? 44 : 30),
      alignment: Alignment.centerLeft,
      onPressed: choose,
      child: DefaultTextStyle.merge(
        style: TextStyle(
          color: entry.enabled ? text : text.withValues(alpha: 0.4),
          fontSize: platformTouch ? 17 : 13,
        ),
        child: Row(
          spacing: 8,
          children: [
            ?checked,
            Flexible(child: child),
          ],
        ),
      ),
    );
  }
}

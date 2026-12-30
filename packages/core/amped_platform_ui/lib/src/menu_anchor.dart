import "package:fluent_ui/fluent_ui.dart" as fluent;
import "package:liquid_glass_widgets/liquid_glass_widgets.dart";
import "package:material_ui/material_ui.dart";

import "logged.dart";
import "platform_look.dart";

/// Whether [look] draws its own menus; the others' are Material's, in the
/// look's theme.
bool drawsOwnMenus(PlatformLook look) =>
    look == PlatformLook.drawnGlass || look == PlatformLook.fluent;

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
class PlatformMenuItemButton extends StatelessWidget {
  /// Takes what [MenuItemButton] takes, of what the app uses.
  const PlatformMenuItemButton({
    required this.child,
    this.onPressed,
    this.style,
    this.leadingIcon,
    this.trailingIcon,
    this.logName,
    super.key,
  });

  /// The action's name.
  final Widget? child;

  /// What picking it does; null dims it.
  final VoidCallback? onPressed;

  /// Material's style for the line.
  final ButtonStyle? style;

  /// What is drawn before [child].
  final Widget? leadingIcon;

  /// What is drawn after [child].
  final Widget? trailingIcon;

  /// The fixed name its use is logged under; nothing is logged without one.
  final String? logName;

  @override
  Widget build(BuildContext context) => MenuItemButton(
    onPressed: Logged.tap(logName, onPressed),
    style: style,
    leadingIcon: leadingIcon,
    trailingIcon: trailingIcon,
    child: child,
  );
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
    this.logName,
    super.key,
  });

  /// The fixed name its use is logged under; nothing is logged without one.
  final String? logName;
  final bool? value;
  final ValueChanged<bool?>? onChanged;
  final Widget child;
  final bool closeOnActivate;

  @override
  Widget build(BuildContext context) => CheckboxMenuButton(
    value: value,
    onChanged: Logged.change(logName, onChanged),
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
    this.logName,
    super.key,
  });

  /// The fixed name its use is logged under; nothing is logged without one.
  final String? logName;
  final T value;
  final T? groupValue;
  final ValueChanged<T?>? onChanged;
  final Widget child;
  final bool closeOnActivate;

  @override
  Widget build(BuildContext context) => RadioMenuButton<T>(
    value: value,
    groupValue: groupValue,
    onChanged: Logged.change(logName, onChanged),
    closeOnActivate: closeOnActivate,
    child: _MenuLabel(child),
  );
}

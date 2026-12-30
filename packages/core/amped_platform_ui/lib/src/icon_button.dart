import "package:fluent_ui/fluent_ui.dart" as fluent;
import "package:material_ui/material_ui.dart";

import "logged.dart";
import "platform_look.dart";

/// An [IconButton] in the platform's look.
class PlatformIconButton extends StatelessWidget {
  /// Takes what [IconButton] takes, of what the app uses.
  const PlatformIconButton({
    required this.onPressed,
    required this.icon,
    this.tooltip,
    this.iconSize,
    this.color,
    this.style,
    this.visualDensity,
    this.padding,
    this.constraints,
    this.isSelected,
    this.selectedIcon,
    this.logName,
    super.key,
  }) : _tonal = false;

  /// As the unnamed constructor, with a soft fill.
  const PlatformIconButton.filledTonal({
    required this.onPressed,
    required this.icon,
    this.tooltip,
    this.iconSize,
    this.color,
    this.style,
    this.visualDensity,
    this.padding,
    this.constraints,
    this.isSelected,
    this.selectedIcon,
    this.logName,
    super.key,
  }) : _tonal = true;

  /// The fixed name its use is logged under; nothing is logged without one.
  final String? logName;

  /// What a press does; null disables the button.
  final VoidCallback? onPressed;

  /// The picture on the button.
  final Widget icon;

  /// What a hover or a long press says it does.
  final String? tooltip;

  /// How large [icon] is drawn.
  final double? iconSize;

  /// The color [icon] is drawn in.
  final Color? color;

  /// Material's style; Fluent does not take it.
  final ButtonStyle? style;

  /// How tightly Material lays it out.
  final VisualDensity? visualDensity;

  /// The room around [icon].
  final EdgeInsetsGeometry? padding;

  /// How small and how large the button may be.
  final BoxConstraints? constraints;

  /// Whether a button that stays chosen is; null for one that only presses.
  final bool? isSelected;

  /// What a chosen button shows in place of [icon].
  final Widget? selectedIcon;

  /// Whether it has a soft fill.
  final bool _tonal;

  @override
  Widget build(BuildContext context) {
    final press = Logged.tap(logName, onPressed);
    if (PlatformLookScope.of(context) != PlatformLook.fluent) {
      if (_tonal) {
        return IconButton.filledTonal(
          onPressed: press,
          icon: icon,
          tooltip: tooltip,
          iconSize: iconSize,
          color: color,
          style: style,
          visualDensity: visualDensity,
          padding: padding,
          constraints: constraints,
          isSelected: isSelected,
          selectedIcon: selectedIcon,
        );
      }
      return IconButton(
        onPressed: press,
        icon: icon,
        tooltip: tooltip,
        iconSize: iconSize,
        color: color,
        style: style,
        visualDensity: visualDensity,
        padding: padding,
        constraints: constraints,
        isSelected: isSelected,
        selectedIcon: selectedIcon,
      );
    }
    final chosen = isSelected ?? false;
    final drawn = IconTheme.merge(
      data: IconThemeData(size: iconSize ?? 16, color: color),
      child: chosen ? selectedIcon ?? icon : icon,
    );
    // Fluent's standard button has a fill of its own.
    final button = chosen
        ? fluent.ToggleButton(
            checked: true,
            onChanged: press == null ? null : (_) => press(),
            child: drawn,
          )
        : _tonal
        ? fluent.Button(onPressed: press, child: drawn)
        : fluent.IconButton(onPressed: press, icon: drawn);
    return tooltip == null
        ? button
        : fluent.Tooltip(message: tooltip, child: button);
  }
}

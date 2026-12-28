import "package:amped_theme/amped_theme.dart";
import "package:fluent_ui/fluent_ui.dart" as fluent;
import "package:liquid_glass_widgets/liquid_glass_widgets.dart";
import "package:material_ui/material_ui.dart";

import "platform_look.dart";

/// How much a button stands out.
enum _Emphasis { filled, tonal, outlined, text }

/// A [FilledButton] in the platform's look.
class PlatformFilledButton extends StatelessWidget {
  const PlatformFilledButton({
    required this.onPressed,
    required this.child,
    this.style,
    this.autofocus = false,
    this.tint,
    this.destructive = false,
    super.key,
  }) : icon = null,
       _emphasis = _Emphasis.filled;

  const PlatformFilledButton.icon({
    required this.onPressed,
    required this.icon,
    required Widget label,
    this.style,
    this.autofocus = false,
    this.tint,
    this.destructive = false,
    super.key,
  }) : child = label,
       _emphasis = _Emphasis.filled;

  const PlatformFilledButton.tonal({
    required this.onPressed,
    required this.child,
    this.style,
    this.autofocus = false,
    this.tint,
    this.destructive = false,
    super.key,
  }) : icon = null,
       _emphasis = _Emphasis.tonal;

  const PlatformFilledButton.tonalIcon({
    required this.onPressed,
    required this.icon,
    required Widget label,
    this.style,
    this.autofocus = false,
    this.tint,
    this.destructive = false,
    super.key,
  }) : child = label,
       _emphasis = _Emphasis.tonal;

  final VoidCallback? onPressed;
  final Widget child;
  final Widget? icon;
  final ButtonStyle? style;
  final bool autofocus;
  final _Emphasis _emphasis;

  /// The color of the glass, where the button is drawn as glass.
  final Color? tint;

  /// Whether pressing it removes something: it is filled with the error color.
  final bool destructive;

  @override
  Widget build(BuildContext context) {
    var tint = this.tint;
    var style = this.style;
    if (destructive) {
      final colors = Theme.of(context).colorScheme;
      // Glass takes its color from the tint: a fill in the style would be
      // drawn as Material's button.
      if (PlatformLookScope.of(context) == PlatformLook.drawnGlass) {
        tint = colors.error;
      } else {
        style = ButtonStyle(
          backgroundColor: WidgetStatePropertyAll(colors.error),
          foregroundColor: WidgetStatePropertyAll(colors.onError),
        ).merge(style);
      }
    }
    return _Button(
      _emphasis,
      onPressed,
      child,
      icon,
      style,
      autofocus,
      tint: tint,
    );
  }
}

/// An [OutlinedButton] in the platform's look.
class PlatformOutlinedButton extends StatelessWidget {
  const PlatformOutlinedButton({
    required this.onPressed,
    required this.child,
    this.style,
    this.autofocus = false,
    super.key,
  }) : icon = null;

  const PlatformOutlinedButton.icon({
    required this.onPressed,
    required this.icon,
    required Widget label,
    this.style,
    this.autofocus = false,
    super.key,
  }) : child = label;

  final VoidCallback? onPressed;
  final Widget child;
  final Widget? icon;
  final ButtonStyle? style;
  final bool autofocus;

  @override
  Widget build(BuildContext context) =>
      _Button(_Emphasis.outlined, onPressed, child, icon, style, autofocus);
}

/// A [TextButton] in the platform's look.
class PlatformTextButton extends StatelessWidget {
  const PlatformTextButton({
    required this.onPressed,
    required this.child,
    this.style,
    this.autofocus = false,
    super.key,
  }) : icon = null;

  const PlatformTextButton.icon({
    required this.onPressed,
    required this.icon,
    required Widget label,
    this.style,
    this.autofocus = false,
    super.key,
  }) : child = label;

  final VoidCallback? onPressed;
  final Widget child;
  final Widget? icon;
  final ButtonStyle? style;
  final bool autofocus;

  @override
  Widget build(BuildContext context) =>
      _Button(_Emphasis.text, onPressed, child, icon, style, autofocus);
}

class _Button extends StatelessWidget {
  const _Button(
    this.emphasis,
    this.onPressed,
    this.child,
    this.icon,
    this.style,
    this.autofocus, {
    this.tint,
  });

  final _Emphasis emphasis;
  final VoidCallback? onPressed;
  final Widget child;
  final Widget? icon;
  final ButtonStyle? style;
  final bool autofocus;
  final Color? tint;

  @override
  // A button with a fill of its own, such as a service's sign-in, keeps it:
  // glass would wash it out, and the other libraries drop its text color.
  Widget build(BuildContext context) => style?.backgroundColor != null
      ? _MaterialButton(this)
      : switch (PlatformLookScope.of(context)) {
          PlatformLook.drawnGlass => _GlassButton(this),
          PlatformLook.fluent => _FluentButton(this),
          // Yaru fills its main button with the accent under this name: its
          // filled button is a faint gray one.
          PlatformLook.yaru when emphasis == _Emphasis.filled => _YaruButton(
            this,
          ),
          _ => _MaterialButton(this),
        };
}

class _MaterialButton extends StatelessWidget {
  const _MaterialButton(this.button);

  final _Button button;

  @override
  Widget build(BuildContext context) {
    final _Button(:onPressed, :child, :icon, :style, :autofocus) = button;
    return switch ((button.emphasis, icon)) {
      (_Emphasis.filled, null) => FilledButton(
        onPressed: onPressed,
        style: style,
        autofocus: autofocus,
        child: child,
      ),
      (_Emphasis.filled, final icon?) => FilledButton.icon(
        onPressed: onPressed,
        style: style,
        autofocus: autofocus,
        icon: icon,
        label: child,
      ),
      (_Emphasis.tonal, null) => FilledButton.tonal(
        onPressed: onPressed,
        style: style,
        autofocus: autofocus,
        child: child,
      ),
      (_Emphasis.tonal, final icon?) => FilledButton.tonalIcon(
        onPressed: onPressed,
        style: style,
        autofocus: autofocus,
        icon: icon,
        label: child,
      ),
      (_Emphasis.outlined, null) => OutlinedButton(
        onPressed: onPressed,
        style: style,
        autofocus: autofocus,
        child: child,
      ),
      (_Emphasis.outlined, final icon?) => OutlinedButton.icon(
        onPressed: onPressed,
        style: style,
        autofocus: autofocus,
        icon: icon,
        label: child,
      ),
      (_Emphasis.text, null) => TextButton(
        onPressed: onPressed,
        style: style,
        autofocus: autofocus,
        child: child,
      ),
      (_Emphasis.text, final icon?) => TextButton.icon(
        onPressed: onPressed,
        style: style,
        autofocus: autofocus,
        icon: icon,
        label: child,
      ),
    };
  }
}

class _YaruButton extends StatelessWidget {
  const _YaruButton(this.button);

  final _Button button;

  @override
  Widget build(BuildContext context) {
    final _Button(:onPressed, :child, :icon, :style, :autofocus) = button;
    return icon == null
        ? ElevatedButton(
            onPressed: onPressed,
            style: style,
            autofocus: autofocus,
            child: child,
          )
        : ElevatedButton.icon(
            onPressed: onPressed,
            style: style,
            autofocus: autofocus,
            icon: icon,
            label: child,
          );
  }
}

/// The icon and the label, side by side.
class _Content extends StatelessWidget {
  const _Content(this.button);

  final _Button button;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    mainAxisAlignment: MainAxisAlignment.center,
    spacing: 6,
    // The label gives way where the button has less room than it needs.
    children: [
      ?button.icon,
      Flexible(
        child: DefaultTextStyle.merge(
          overflow: TextOverflow.ellipsis,
          child: button.child,
        ),
      ),
    ],
  );
}

class _GlassButton extends StatelessWidget {
  const _GlassButton(this.button);

  final _Button button;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final enabled = button.onPressed != null;
    final filled = button.emphasis == _Emphasis.filled;
    final plain = button.emphasis == _Emphasis.text;
    final foreground = filled
        ? colors.onPrimary
        : plain
        ? context.amped.accent
        : context.amped.text;
    // A style's least height, so a button can be sized for a finger.
    final height =
        button.style?.minimumSize?.resolve(const {})?.height ??
        (platformTouch ? 44 : 30);
    final large = height >= 44;
    return Opacity(
      opacity: enabled ? 1 : 0.45,
      child: IntrinsicWidth(
        child: GlassButton.custom(
          onTap: button.onPressed ?? () {},
          enabled: enabled,
          autofocus: button.autofocus,
          height: height,
          shape: LiquidRoundedSuperellipse(borderRadius: height / 2),
          style: plain
              ? GlassButtonStyle.transparent
              : filled
              ? GlassButtonStyle.prominent
              : GlassButtonStyle.filled,
          tintColor: filled ? button.tint ?? context.amped.accent : null,
          useOwnLayer: true,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14),
            child: IconTheme.merge(
              data: IconThemeData(color: foreground, size: large ? 20 : 16),
              child: DefaultTextStyle.merge(
                style: TextStyle(
                  fontFamily: PlatformLook.drawnGlass.fontFamily,
                  fontSize: large ? 16 : 13,
                  fontWeight: FontWeight.w600,
                  color: foreground,
                ),
                maxLines: 1,
                child: _Content(button),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _FluentButton extends StatelessWidget {
  const _FluentButton(this.button);

  final _Button button;

  @override
  Widget build(BuildContext context) {
    return switch (button.emphasis) {
      _Emphasis.filled => fluent.FilledButton(
        onPressed: button.onPressed,
        autofocus: button.autofocus,
        child: _Content(button),
      ),
      _Emphasis.tonal || _Emphasis.outlined => fluent.Button(
        onPressed: button.onPressed,
        autofocus: button.autofocus,
        child: _Content(button),
      ),
      _Emphasis.text => fluent.HyperlinkButton(
        onPressed: button.onPressed,
        autofocus: button.autofocus,
        child: _Content(button),
      ),
    };
  }
}

/// An [IconButton] in the platform's look.
class PlatformIconButton extends StatelessWidget {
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
    super.key,
  }) : _tonal = false;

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
    super.key,
  }) : _tonal = true;

  final VoidCallback? onPressed;
  final Widget icon;
  final String? tooltip;
  final double? iconSize;
  final Color? color;
  final ButtonStyle? style;
  final VisualDensity? visualDensity;
  final EdgeInsetsGeometry? padding;
  final BoxConstraints? constraints;

  /// Whether a button that stays chosen is; null for one that only presses.
  final bool? isSelected;

  /// What a chosen button shows in place of [icon].
  final Widget? selectedIcon;
  final bool _tonal;

  @override
  Widget build(BuildContext context) {
    if (PlatformLookScope.of(context) != PlatformLook.fluent) {
      if (_tonal) {
        return IconButton.filledTonal(
          onPressed: onPressed,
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
        onPressed: onPressed,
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
    final press = onPressed;
    final button = chosen
        ? fluent.ToggleButton(
            checked: true,
            onChanged: press == null ? null : (_) => press(),
            child: drawn,
          )
        : _tonal
        ? fluent.Button(onPressed: onPressed, child: drawn)
        : fluent.IconButton(onPressed: onPressed, icon: drawn);
    return tooltip == null
        ? button
        : fluent.Tooltip(message: tooltip, child: button);
  }
}

import "package:amped_theme/amped_theme.dart";
import "package:flutter/widgets.dart";

import "icons.dart";
import "pressable.dart";

/// How a button of the studio looks: a box that rests, is pointed at, is
/// switched on, or is unavailable.
class StudioBox extends StatelessWidget {
  const StudioBox({
    required this.state,
    required this.child,
    this.on = false,
    this.fill,
    this.padding = const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
    this.minHeight = 36,
    this.radius = 9,
    super.key,
  });

  final PressState state;
  final Widget child;

  /// Whether the button is switched on, or its menu is open.
  final bool on;

  /// Fills the box with this whatever its state, but for the edge of one hovered.
  final Color? fill;
  final EdgeInsets padding;
  final double minHeight;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final lit = state.hovered || on;
    final box = Container(
      constraints: BoxConstraints(minHeight: minHeight),
      padding: padding,
      decoration: BoxDecoration(
        color:
            fill ??
            (on
                ? context.amped.controlOn
                : (state.hovered
                      ? context.amped.controlHover
                      : context.amped.control)),
        border: Border.all(
          color: lit
              ? context.amped.accentSoft
              : fill ?? context.amped.controlLine,
        ),
        borderRadius: BorderRadius.circular(radius),
      ),
      child: child,
    );
    return Opacity(
      opacity: state.enabled ? 1 : 0.45,
      child: state.focused ? _FocusRing(radius: radius, child: box) : box,
    );
  }
}

/// [child] with the ring that shows it has the focus.
class _FocusRing extends StatelessWidget {
  const _FocusRing({required this.child, required this.radius});

  final Widget child;
  final double radius;

  @override
  Widget build(BuildContext context) => Stack(
    clipBehavior: Clip.none,
    children: [
      child,
      Positioned(
        left: -4,
        top: -4,
        right: -4,
        bottom: -4,
        child: IgnorePointer(
          child: DecoratedBox(
            decoration: BoxDecoration(
              border: Border.all(color: context.amped.hot, width: 2),
              borderRadius: BorderRadius.circular(radius + 4),
            ),
          ),
        ),
      ),
    ],
  );
}

/// A button: an icon, then a label.
class StudioButton extends StatelessWidget {
  const StudioButton({
    required this.label,
    required this.onPressed,
    this.icon,
    this.pressedIcon,
    this.pressed,
    this.iconOnly = false,
    this.compact = false,
    this.autofocus = false,
    this.danger = false,
    this.primary = false,
    this.semanticLabel,
    this.focusNode,
    super.key,
  });

  final String label;
  final VoidCallback? onPressed;
  final StudioIcon? icon;

  /// The icon a toggle shows while it is on.
  final StudioIcon? pressedIcon;

  /// Whether a toggle is on; null for a button that isn't one.
  final bool? pressed;
  final bool iconOnly;

  /// A button that fits in a panel's heading.
  final bool compact;
  final bool autofocus;

  /// A button that destroys something: worded in the color of errors.
  final bool danger;

  /// The button to notice: filled with the accent.
  final bool primary;

  /// What a screen reader says, where that is more than [label].
  final String? semanticLabel;
  final FocusNode? focusNode;

  @override
  Widget build(BuildContext context) {
    return Pressable(
      onPressed: onPressed,
      autofocus: autofocus,
      focusNode: focusNode,
      semanticLabel: semanticLabel ?? label,
      toggled: pressed,
      builder: (context, state) {
        final shown = (pressed ?? false) ? (pressedIcon ?? icon) : icon;
        final fill = primary ? context.amped.accent : null;
        // White where it reads on the accent, black where the accent is light.
        final color = fill != null
            ? (1.05 / (fill.computeLuminance() + 0.05) >= 4.5
                  ? const Color(0xFFFFFFFF)
                  : const Color(0xFF000000))
            : (danger ? context.amped.bad : context.amped.text);
        return StudioBox(
          state: state,
          on: pressed ?? false,
          fill: fill,
          minHeight: compact ? 28 : 36,
          padding: compact
              ? const EdgeInsets.symmetric(horizontal: 10, vertical: 2)
              : (iconOnly
                    ? const EdgeInsets.symmetric(horizontal: 9, vertical: 6)
                    : const EdgeInsets.symmetric(horizontal: 14, vertical: 6)),
          child: DefaultTextStyle(
            style:
                (compact
                        ? AmpedText.button.copyWith(
                            color: context.amped.text,
                            fontSize: 12.8,
                          )
                        : AmpedText.button.copyWith(color: context.amped.text))
                    .copyWith(color: color),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (shown != null) StudioIconView(shown, color: color),
                if (shown != null && !iconOnly) const SizedBox(width: 8),
                if (!iconOnly) Flexible(child: Text(label)),
              ],
            ),
          ),
        );
      },
    );
  }
}

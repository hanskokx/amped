import "package:material_ui/material_ui.dart";

import "platform_look.dart";

/// A [ListTile] in the platform's look, which the look's theme draws, as it
/// does the rows with a checkbox, a switch or a radio button. It takes what
/// [ListTile] takes, of what the app uses.
class PlatformListTile extends StatelessWidget {
  const PlatformListTile({
    this.leading,
    this.title,
    this.subtitle,
    this.trailing,
    this.onTap,
    this.onLongPress,
    this.selected = false,
    this.enabled = true,
    this.dense,
    this.contentPadding,
    this.visualDensity,
    this.shape,
    super.key,
  });

  final Widget? leading;
  final Widget? title;
  final Widget? subtitle;
  final Widget? trailing;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final bool selected;
  final bool enabled;
  final bool? dense;
  final EdgeInsetsGeometry? contentPadding;
  final VisualDensity? visualDensity;
  final ShapeBorder? shape;

  @override
  Widget build(BuildContext context) => ListTile(
    leading: leading,
    title: title,
    subtitle: subtitle,
    trailing: trailing,
    onTap: onTap,
    onLongPress: onLongPress,
    selected: selected,
    enabled: enabled,
    dense: dense,
    contentPadding: contentPadding,
    visualDensity: visualDensity,
    shape: shape,
  );
}

/// A [Divider] in the platform's look: a hairline on Apple platforms.
class PlatformDivider extends StatelessWidget {
  const PlatformDivider({this.height, this.indent, this.endIndent, super.key});

  final double? height;
  final double? indent;
  final double? endIndent;

  @override
  Widget build(BuildContext context) => Divider(
    height: height,
    indent: indent,
    endIndent: endIndent,
    thickness: PlatformLookScope.of(context) == PlatformLook.drawnGlass
        ? 0
        : null,
  );
}

/// A rule between two things side by side, in the look's weight.
class PlatformVerticalDivider extends StatelessWidget {
  const PlatformVerticalDivider({this.width, super.key});

  final double? width;

  @override
  Widget build(BuildContext context) => VerticalDivider(
    width: width,
    thickness: PlatformLookScope.of(context) == PlatformLook.drawnGlass
        ? 0
        : null,
  );
}

import "package:fluent_ui/fluent_ui.dart" as fluent;
import "package:material_ui/material_ui.dart";

import "platform_look.dart";

/// A [ListTile] in the platform's look: Windows' own there, and elsewhere
/// Material's as the look's theme draws it. It takes what [ListTile] takes, of
/// what the app uses.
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
  Widget build(BuildContext context) =>
      PlatformLookScope.of(context) == PlatformLook.fluent
      ? _FluentRow(this)
      : ListTile(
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

class _FluentRow extends StatelessWidget {
  const _FluentRow(this.row);

  final PlatformListTile row;

  @override
  Widget build(BuildContext context) {
    final press = row.enabled ? row.onTap : null;
    final padding = row.contentPadding ?? fluent.kDefaultListTilePadding;
    final tile = row.selected
        ? fluent.ListTile.selectable(
            selected: true,
            leading: row.leading,
            title: row.title,
            subtitle: row.subtitle,
            trailing: row.trailing,
            onPressed: press,
            contentPadding: padding,
          )
        : fluent.ListTile(
            leading: row.leading,
            title: row.title,
            subtitle: row.subtitle,
            trailing: row.trailing,
            onPressed: press,
            contentPadding: padding,
          );
    return Opacity(
      opacity: row.enabled ? 1 : 0.4,
      child: GestureDetector(
        onLongPress: row.enabled ? row.onLongPress : null,
        child: tile,
      ),
    );
  }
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

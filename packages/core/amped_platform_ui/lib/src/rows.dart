import "package:fluent_ui/fluent_ui.dart" as fluent;
import "package:material_ui/material_ui.dart";

import "logged.dart";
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
    this.textColor,
    this.selectedTileColor,
    this.logName,
    super.key,
  });

  /// The fixed name its use is logged under; nothing is logged without one.
  final String? logName;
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
  final Color? textColor;
  final Color? selectedTileColor;

  /// [onTap], logged.
  VoidCallback? get _tap => Logged.tap(logName, onTap);

  /// [onLongPress], logged.
  VoidCallback? get _longPress => Logged.tap(logName, onLongPress);

  @override
  Widget build(BuildContext context) =>
      PlatformLookScope.of(context) == PlatformLook.fluent
      ? _FluentRow(this)
      : ListTile(
          leading: leading,
          title: title,
          subtitle: subtitle,
          trailing: trailing,
          onTap: _tap,
          onLongPress: _longPress,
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
    final press = row.enabled ? row._tap : null;
    final padding = row.contentPadding ?? fluent.kDefaultListTilePadding;
    final ink = row.textColor;
    final title = ink == null || row.title == null
        ? row.title
        : DefaultTextStyle.merge(
            style: TextStyle(color: ink),
            child: row.title!,
          );
    final fill = row.selectedTileColor;
    final tile = row.selected
        ? fluent.ListTile.selectable(
            selected: true,
            tileColor: fill == null
                ? null
                : WidgetStateColor.resolveWith(
                    (_) => fill,
                  ),
            leading: row.leading,
            title: title,
            subtitle: row.subtitle,
            trailing: row.trailing,
            onPressed: press,
            contentPadding: padding,
          )
        : fluent.ListTile(
            leading: row.leading,
            title: title,
            subtitle: row.subtitle,
            trailing: row.trailing,
            onPressed: press,
            contentPadding: padding,
          );
    return Opacity(
      opacity: row.enabled ? 1 : 0.4,
      child: GestureDetector(
        onLongPress: row.enabled ? row._longPress : null,
        child: tile,
      ),
    );
  }
}

/// A [Divider] in the platform's look: a hairline on Apple platforms.
class PlatformDivider extends StatelessWidget {
  const PlatformDivider({
    this.height,
    this.indent,
    this.endIndent,
    this.color,
    super.key,
  });

  final double? height;
  final double? indent;
  final double? endIndent;
  final Color? color;

  @override
  Widget build(BuildContext context) => Divider(
    color: color,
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

/// A list whose rows are dragged into another order. It takes what
/// [ReorderableListView.builder] takes, of what the app uses.
class PlatformReorderableListView extends StatelessWidget {
  const PlatformReorderableListView.builder({
    required this.itemBuilder,
    required this.itemCount,
    required this.onReorderItem,
    this.buildDefaultDragHandles = true,
    this.header,
    this.footer,
    this.padding,
    this.scrollDirection = Axis.vertical,
    this.shrinkWrap = false,
    this.physics,
    this.logName,
    super.key,
  });

  /// The fixed name its use is logged under; nothing is logged without one.
  final String? logName;
  final IndexedWidgetBuilder itemBuilder;
  final int itemCount;
  final void Function(int from, int to) onReorderItem;
  final bool buildDefaultDragHandles;
  final Widget? header;
  final Widget? footer;
  final EdgeInsets? padding;
  final Axis scrollDirection;
  final bool shrinkWrap;
  final ScrollPhysics? physics;

  @override
  Widget build(BuildContext context) => ReorderableListView.builder(
    itemBuilder: itemBuilder,
    itemCount: itemCount,
    onReorderItem: logName == null
        ? onReorderItem
        : (from, to) => Logged.tap(logName, () => onReorderItem(from, to))!(),
    buildDefaultDragHandles: buildDefaultDragHandles,
    header: header,
    footer: footer,
    padding: padding,
    scrollDirection: scrollDirection,
    shrinkWrap: shrinkWrap,
    physics: physics,
  );
}

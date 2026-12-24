import "package:flutter/widgets.dart";
import "package:window_dock/window_dock.dart";

/// Shows a menu when the empty space of [child] is right-clicked or, with
/// [touch], long pressed.
///
/// A row, a cover or a heading inside [child] that has a menu of its own
/// takes the press first, so this one opens only where nothing else is. With
/// no [items], or nowhere to [show] them, [child] is left as it is.
class EmptySpaceMenu extends StatelessWidget {
  const EmptySpaceMenu({
    super.key,
    required this.items,
    required this.show,
    required this.child,
    this.touch = false,
  });

  final List<NativeMenuItem> items;

  /// How a menu is shown; null where there is none to show.
  final void Function(List<NativeMenuItem> items)? show;

  /// Whether a long press opens the menu, as a right-click does.
  final bool touch;

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final show = this.show;
    if (show == null || items.isEmpty) return child;
    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onSecondaryTap: () => show(items),
      onLongPress: touch ? () => show(items) : null,
      child: child,
    );
  }
}

/// The empty space of the Media Library panel [panel], whose menu [onMenu]
/// opens; null leaves [child] as it is.
class PanelSpace extends StatelessWidget {
  PanelSpace({
    required this.panel,
    required this.onMenu,
    required this.child,
    this.touch = false,
  }) : super(key: ValueKey("panel-space:$panel"));

  final String panel;
  final VoidCallback? onMenu;

  /// Whether a long press opens the menu, as a right-click does.
  final bool touch;

  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (onMenu == null) return child;
    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onSecondaryTap: onMenu,
      onLongPress: touch ? onMenu : null,
      child: child,
    );
  }
}

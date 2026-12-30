import "package:flutter/services.dart";
import "package:material_ui/material_ui.dart";

import "logged.dart";
import "menu_anchor.dart";
import "platform_look.dart";

/// One menu of a [PlatformMenuStrip].
class MenuStripMenu {
  const MenuStripMenu({
    required this.id,
    required this.label,
    required this.entries,
  });

  final String id;
  final String label;
  final List<MenuStripEntry> entries;
}

/// A line of a menu.
sealed class MenuStripEntry {
  const MenuStripEntry();
}

class MenuStripDivider extends MenuStripEntry {
  const MenuStripDivider();
}

class MenuStripItem extends MenuStripEntry {
  const MenuStripItem({
    required this.id,
    required this.label,
    this._onSelected,
    this.shortcut,
    this.checked,
    this.logName,
  });

  /// The fixed name its use is logged under; nothing is logged without one.
  final String? logName;
  final String id;
  final String label;

  /// What picking it does, logging [logName]; null dims it.
  VoidCallback? get onSelected => Logged.tap(logName, _onSelected);

  /// What picking it does.
  final VoidCallback? _onSelected;

  /// The key shown beside it, which the strip does not listen to.
  final SingleActivator? shortcut;

  /// Whether it is ticked; null for one with nothing to tick.
  final bool? checked;
}

class MenuStripSubmenu extends MenuStripEntry {
  const MenuStripSubmenu({
    required this.id,
    required this.label,
    required this.entries,
  });

  final String id;
  final String label;

  /// Empty dims the submenu.
  final List<MenuStripEntry> entries;
}

/// Opens a [PlatformMenuStrip] from the keyboard.
class MenuStripController {
  _PlatformMenuStripState? _strip;

  /// Opens the first menu, with the focus on its name.
  void enter() => _strip?._enter();

  /// Whether a menu is open or the strip has the focus.
  bool get isOpen => _strip?._isOpen ?? false;
}

/// A menu bar in the window: names in a row, each with its menu. Menus that do
/// not fit fold into a last one named [moreLabel].
///
/// Picking an item gives the focus back to what had it before the strip did,
/// and only then runs the item.
class PlatformMenuStrip extends StatefulWidget {
  const PlatformMenuStrip({
    required this.menus,
    required this.moreLabel,
    this.controller,
    super.key,
  });

  final List<MenuStripMenu> menus;
  final String moreLabel;
  final MenuStripController? controller;

  @override
  State<PlatformMenuStrip> createState() => _PlatformMenuStripState();
}

class _PlatformMenuStripState extends State<PlatformMenuStrip> {
  static const double _side = 12;

  final MenuController _menu = MenuController();
  final MenuController _firstMenu = MenuController();
  final FocusNode _first = FocusNode();
  final FocusNode _within = FocusNode(
    canRequestFocus: false,
    skipTraversal: true,
  );

  // What had the focus outside the strip, and what a field there had selected
  // as the strip took it.
  FocusNode? _before;
  TextSelection? _selection;
  bool _wasOpen = false;

  @override
  void initState() {
    super.initState();
    widget.controller?._strip = this;
    FocusManager.instance.addListener(_follow);
    _follow();
  }

  @override
  void didUpdateWidget(PlatformMenuStrip oldWidget) {
    super.didUpdateWidget(oldWidget);
    widget.controller?._strip = this;
  }

  @override
  void dispose() {
    FocusManager.instance.removeListener(_follow);
    if (widget.controller?._strip == this) widget.controller?._strip = null;
    _first.dispose();
    _within.dispose();
    super.dispose();
  }

  bool get _isOpen => _menu.isOpen || _within.hasFocus;

  void _follow() {
    if (_isOpen) {
      final node = _before;
      if (!_wasOpen && node != null && node.context != null) {
        _selection = _field(node)?.textEditingValue.selection;
      }
      _wasOpen = true;
      return;
    }
    _wasOpen = false;
    final node = FocusManager.instance.primaryFocus;
    if (node == null || node == _within || node == _before) return;
    _before = node;
    _selection = null;
  }

  static EditableTextState? _field(FocusNode node) =>
      node.context?.findAncestorStateOfType<EditableTextState>();

  void _restore() {
    final node = _before;
    if (node == null || node.context == null) {
      FocusManager.instance.primaryFocus?.unfocus();
      return;
    }
    final selection = _selection ?? _field(node)?.textEditingValue.selection;
    node.requestFocus();
    if (selection == null) return;
    // A field may select all of its text as it gets the focus again.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (node.context == null) return;
      final field = _field(node);
      field?.userUpdateTextEditingValue(
        field.textEditingValue.copyWith(selection: selection),
        SelectionChangedCause.toolbar,
      );
    });
  }

  // The names of a closed bar take no focus, so entering opens the first menu.
  void _enter() {
    _firstMenu.open();
    WidgetsBinding.instance
      ..addPostFrameCallback((_) => _first.requestFocus())
      ..scheduleFrame();
  }

  void _leave() {
    _menu.close();
    _restore();
  }

  void _pick(VoidCallback run) {
    _restore();
    // After the focus, and the selection, are back.
    WidgetsBinding.instance
      ..addPostFrameCallback(
        (_) => WidgetsBinding.instance
          ..addPostFrameCallback((_) => run())
          ..scheduleFrame(),
      )
      ..scheduleFrame();
  }

  double _width(BuildContext context, String label) {
    final painter = TextPainter(
      text: TextSpan(
        text: label,
        style: Theme.of(context).textTheme.labelLarge,
      ),
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
      maxLines: 1,
    )..layout();
    final width = painter.width + 2 * _side;
    painter.dispose();
    return width;
  }

  // The menus, the last ones folded where [width] does not hold them all.
  List<MenuStripMenu> _fitting(BuildContext context, double width) {
    final widths = [
      for (final menu in widget.menus) _width(context, menu.label),
    ];
    if (widths.fold(0.0, (a, b) => a + b) <= width) return widget.menus;
    var used = _width(context, widget.moreLabel);
    var count = 0;
    while (count < widths.length && used + widths[count] <= width) {
      used += widths[count++];
    }
    return [
      ...widget.menus.take(count),
      MenuStripMenu(
        id: "more",
        label: widget.moreLabel,
        entries: [
          for (final menu in widget.menus.skip(count))
            MenuStripSubmenu(
              id: menu.id,
              label: menu.label,
              entries: menu.entries,
            ),
        ],
      ),
    ];
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final menus = _fitting(context, box.maxWidth);
      final own = MenuSurface.isDrawnFor(PlatformLookScope.of(context));
      return Focus(
        focusNode: _within,
        child: TextFieldTapRegion(
          child: MenuBar(
            controller: _menu,
            style: const MenuStyle(
              backgroundColor: WidgetStatePropertyAll(Color(0x00000000)),
              shadowColor: WidgetStatePropertyAll(Color(0x00000000)),
              surfaceTintColor: WidgetStatePropertyAll(Color(0x00000000)),
              elevation: WidgetStatePropertyAll(0),
              padding: WidgetStatePropertyAll(EdgeInsets.zero),
            ),
            children: [
              for (final (i, menu) in menus.indexed)
                _Leaving(
                  onLeave: _leave,
                  child: SubmenuButton(
                    key: ValueKey(menu.id),
                    controller: i == 0 ? _firstMenu : null,
                    focusNode: i == 0 ? _first : null,
                    menuStyle: own ? MenuSurface.bareStyle : null,
                    style: const ButtonStyle(
                      padding: WidgetStatePropertyAll(
                        EdgeInsets.symmetric(horizontal: _side),
                      ),
                      minimumSize: WidgetStatePropertyAll(Size(0, 32)),
                    ),
                    menuChildren: [
                      if (menu.entries.isNotEmpty)
                        _Entries(
                          entries: menu.entries,
                          onPick: _pick,
                          onLeave: _leave,
                        ),
                    ],
                    child: Text(menu.label),
                  ),
                ),
            ],
          ),
        ),
      );
    },
  );
}

/// Escape from [child], a name or a line of a menu of the bar, leaves the bar.
class _Leaving extends StatelessWidget {
  const _Leaving({required this.onLeave, required this.child});

  final VoidCallback onLeave;
  final Widget child;

  @override
  Widget build(BuildContext context) => CallbackShortcuts(
    bindings: {const SingleActivator(LogicalKeyboardKey.escape): onLeave},
    child: child,
  );
}

/// The lines of one menu, on the look's surface where it has its own.
class _Entries extends StatelessWidget {
  const _Entries({required this.entries, required this.onPick, this.onLeave});

  final List<MenuStripEntry> entries;
  final ValueChanged<VoidCallback> onPick;

  /// Set for a menu of the bar, not for a submenu, which Escape closes alone.
  final VoidCallback? onLeave;

  @override
  Widget build(BuildContext context) {
    final look = PlatformLookScope.of(context);
    final ticks = entries.any((e) => e is MenuStripItem && e.checked != null);
    final lines = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final entry in entries)
          switch (entry) {
            MenuStripDivider() => const Divider(height: 9),
            MenuStripSubmenu() => TextFieldTapRegion(
              child: SubmenuButton(
                key: ValueKey(entry.id),
                menuStyle: MenuSurface.isDrawnFor(look)
                    ? MenuSurface.bareStyle
                    : null,
                menuChildren: [
                  if (entry.entries.isNotEmpty)
                    _Entries(entries: entry.entries, onPick: onPick),
                ],
                child: Text(entry.label),
              ),
            ),
            MenuStripItem() => _Line(
              item: entry,
              ticks: ticks,
              onPick: onPick,
              onLeave: onLeave,
            ),
          },
      ],
    );
    return MenuSurface.isDrawnFor(look)
        ? MenuSurface(look: look, child: lines)
        : lines;
  }
}

/// One item of a menu.
class _Line extends StatelessWidget {
  const _Line({
    required this.item,
    required this.ticks,
    required this.onPick,
    required this.onLeave,
  });

  final MenuStripItem item;

  /// Whether the menu has ticked items, so that every one keeps room for one.
  final bool ticks;
  final ValueChanged<VoidCallback> onPick;
  final VoidCallback? onLeave;

  @override
  Widget build(BuildContext context) {
    final run = item.onSelected;
    final button = MenuItemButton(
      key: ValueKey(item.id),
      shortcut: item.shortcut,
      leadingIcon: ticks
          ? SizedBox(
              width: 18,
              child: item.checked ?? false
                  ? const Icon(Icons.check, size: 18)
                  : null,
            )
          : null,
      onPressed: run == null ? null : () => onPick(run),
      child: Text(item.label),
    );
    final leave = onLeave;
    return TextFieldTapRegion(
      child: MergeSemantics(
        child: Semantics(
          checked: item.checked,
          child: leave == null
              ? button
              : _Leaving(onLeave: leave, child: button),
        ),
      ),
    );
  }
}

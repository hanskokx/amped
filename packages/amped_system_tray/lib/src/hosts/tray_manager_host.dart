import "dart:convert";
import "dart:io";
import "dart:ui" show VoidCallback;

import "package:amped_logging/amped_logging.dart";
import "package:amped_tray/amped_tray.dart";
import "package:tray_manager/tray_manager.dart" as tray;
import "package:window_dock/window_dock.dart";

/// The tray on Windows and Linux, over the `tray_manager` package. macOS has
/// its own host in `amped_tray`; this one goes when those two do.
class TrayManagerHost implements TrayHost {
  tray.TrayIcon? _icon;
  tray.ListenerId? _trayListenerId;
  Object? _iconImage;

  final List<tray.Menu> _menus = [];
  final List<tray.MenuItem> _menuItems = [];
  final List<_Binding> _bindings = [];
  final List<tray.Image> _itemImages = [];

  @override
  bool get available => _icon != null;

  @override
  Future<bool> start({
    required String iconAsset,
    required String tooltip,
    required List<NativeMenuItem> items,
    VoidCallback? onActivate,
  }) async {
    final icon = tray.TrayIcon.create();
    if (icon == null) {
      _log("The system could not create a tray icon", level: Level.warning);
      return false;
    }
    _icon = icon;

    final iconImage = tray.ImageAsset.fromAsset(iconAsset);
    if (iconImage != null) {
      icon.icon = iconImage;
      _iconImage = iconImage;
    } else {
      _log("The tray icon image did not load", level: Level.warning);
    }
    icon.setTooltip(tooltip);

    if (!_buildMenu(icon, items)) {
      _log("The tray menu could not be created", level: Level.warning);
      return false;
    }
    icon.setContextMenuTrigger(tray.ContextMenuTrigger.rightClicked);
    // On Windows this is false when the taskbar did not accept the icon, and
    // the bounds are all zero when it cannot say where the icon is. Linux
    // registers with the panel later and never reports bounds.
    final shown = icon.setVisible(true);
    final bounds = icon.getBounds();
    _log(
      "Tray icon set up",
      metadata: {
        "shown": shown,
        "bounds":
            "${bounds.x}, ${bounds.y}, ${bounds.width} x ${bounds.height}",
      },
      level: shown ? Level.info : Level.warning,
    );
    _trayListenerId = icon.addListener((event) {
      if (event is tray.TrayIconClickedEvent) onActivate?.call();
    });
    return true;
  }

  static void _log(
    String message, {
    required Level level,
    Map<String, Object?>? metadata,
  }) => Arcane.log(message, level: level, metadata: metadata, module: "Tray");

  /// Builds the context menu of [icon] from [items].
  bool _buildMenu(tray.TrayIcon icon, List<NativeMenuItem> items) {
    final menu = tray.Menu.create();
    if (menu == null) return false;
    _menus.add(menu);
    _addItems(menu, items);
    icon.setContextMenu(menu);
    return true;
  }

  @override
  void setMenu(List<NativeMenuItem> items) {
    final icon = _icon;
    if (icon == null) return;
    _bindings.clear();
    _itemImages.clear();
    icon.setContextMenu(null);
    _disposeMenus();
    _buildMenu(icon, items);
  }

  @override
  void update(List<NativeMenuItem> items, {bool partial = false}) {
    // A Linux panel keeps the menu it was given and is told of a new one, not
    // of a change in the old: a check that moved shows only in a new menu.
    if (!partial && Platform.isLinux && _checksMoved(items)) {
      setMenu(items);
      return;
    }
    for (final binding in _bindings) {
      if (partial && binding.path.first >= items.length) continue;
      final item = _itemAtPath(items, binding.path);
      if (item == null || (partial && !item.live)) continue;
      binding.menuItem
        ..label = item.label
        ..isEnabled = item.enabled;
      if (item.checkable) {
        binding.menuItem.state = item.checked
            ? tray.MenuItemState.checked
            : tray.MenuItemState.unchecked;
      }
    }
  }

  @override
  void dispose() {
    final icon = _icon;
    if (icon != null) {
      final listenerId = _trayListenerId;
      if (listenerId != null) icon.removeListener(listenerId);
      _trayListenerId = null;
      icon
        ..setVisible(false)
        ..setContextMenu(null)
        ..icon = null
        ..dispose();
      _icon = null;
    }
    _disposeMenus();
    _bindings.clear();
    _itemImages.clear();
    // The picture lives as long as the tray icon that shows it.
    if (_iconImage != null) _iconImage = null;
  }

  void _disposeMenus() {
    for (final menu in _menus.reversed) {
      menu.dispose();
    }
    for (final menuItem in _menuItems) {
      menuItem.dispose();
    }
    _menus.clear();
    _menuItems.clear();
  }

  void _addItems(
    tray.Menu menu,
    List<NativeMenuItem> definitions, {
    List<int> path = const [],
  }) {
    for (var index = 0; index < definitions.length; index++) {
      final definition = definitions[index];
      if (definition.separator) {
        menu.addSeparator();
        continue;
      }
      // Only the macOS host shows a now-playing card.
      if (definition.card != null) continue;

      final type = definition.children.isNotEmpty
          ? tray.MenuItemType.submenu
          : definition.checkable
          ? tray.MenuItemType.checkbox
          : tray.MenuItemType.normal;
      final menuItem = tray.MenuItem.createWithLabelAndType(
        definition.label,
        type,
      );
      if (menuItem == null) continue;
      _menuItems.add(menuItem);
      menuItem.isEnabled = definition.enabled;

      final itemPath = [...path, index];
      if (definition.checkable) {
        menuItem.state = definition.checked
            ? tray.MenuItemState.checked
            : tray.MenuItemState.unchecked;
      }
      if (definition.checkable || definition.live) {
        _bindings.add(_Binding(itemPath, menuItem));
      }
      final bytes = definition.icon;
      if (bytes != null && !Platform.isMacOS) {
        final picture = tray.Image.fromBase64(base64Encode(bytes));
        if (picture != null) {
          _itemImages.add(picture);
          menuItem.icon = picture;
        }
      }

      if (definition.children.isNotEmpty) {
        final submenu = tray.Menu.create();
        if (submenu != null) {
          _menus.add(submenu);
          _addItems(submenu, definition.children, path: itemPath);
          menuItem.submenu = submenu;
        }
      }

      menuItem.addListener((event) {
        if (event is tray.MenuItemClickedEvent) {
          definition.onSelected?.call();
        }
      });
      menu.addItem(menuItem);
    }
  }

  /// Whether any check box of the menu is not as [items] say.
  bool _checksMoved(List<NativeMenuItem> items) {
    for (final binding in _bindings) {
      final item = _itemAtPath(items, binding.path);
      if (item == null || !item.checkable) continue;
      final shown = binding.menuItem.state == tray.MenuItemState.checked;
      if (shown != item.checked) return true;
    }
    return false;
  }

  NativeMenuItem? _itemAtPath(List<NativeMenuItem> items, List<int> path) {
    var currentItems = items;
    NativeMenuItem? current;
    for (var index = 0; index < path.length; index++) {
      final itemIndex = path[index];
      if (itemIndex >= currentItems.length) return null;
      current = currentItems[itemIndex];
      if (index < path.length - 1) currentItems = current.children;
    }
    return current;
  }
}

class _Binding {
  const _Binding(this.path, this.menuItem);

  final List<int> path;
  final tray.MenuItem menuItem;
}

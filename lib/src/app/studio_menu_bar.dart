import "dart:async";

import "package:amped_platform_ui/amped_platform_ui.dart";
import "package:flutter/services.dart";
import "package:flutter/widgets.dart";

/// The skin studio's menus in the system's menu bar, while its window is the
/// active one.
class StudioMenuBar {
  StudioMenuBar({required this.channel, required this.isFront});

  final MethodChannel channel;

  /// Whether the studio's window is the active one.
  final bool Function() isFront;

  List<MenuStripMenu>? _menus;
  // What each item does now.
  Map<String, VoidCallback> _actions = const {};
  List<Object?>? _sent;

  /// Keeps [menus] as the studio's, and shows them if it is in front.
  void show(List<MenuStripMenu>? menus) {
    _menus = menus;
    _actions = {
      for (final menu in menus ?? const <MenuStripMenu>[])
        ..._runs(menu.entries),
    };
    _send();
  }

  /// Another window became the active one.
  void frontChanged() => _send();

  /// The item [id] was picked in the system's menu bar. One that is gone or
  /// dimmed since does nothing, nor does one picked after another window came
  /// to the front.
  void picked(String id) {
    if (isFront()) _actions[id]?.call();
  }

  void dispose() => show(null);

  void _send() {
    final menus = _menus;
    final wanted = menus == null || !isFront()
        ? null
        : [
            for (final menu in menus)
              {
                "id": menu.id,
                "label": menu.label,
                "entries": _entries(menu.entries),
              },
          ];
    if (_same(wanted, _sent)) return;
    _sent = wanted;
    unawaited(_invoke(wanted));
  }

  // Menus are best-effort: a runner without them is left as it is.
  Future<void> _invoke(List<Object?>? menus) async {
    try {
      await channel.invokeMethod("setDocumentMenus", menus);
    } on MissingPluginException {
      // No menu bar here.
    }
  }

  static bool _same(Object? a, Object? b) => switch ((a, b)) {
    (final List<Object?> a, final List<Object?> b) =>
      a.length == b.length &&
          Iterable<int>.generate(a.length).every((i) => _same(a[i], b[i])),
    (final Map<Object?, Object?> a, final Map<Object?, Object?> b) =>
      a.length == b.length && a.keys.every((key) => _same(a[key], b[key])),
    _ => a == b,
  };

  static Map<String, VoidCallback> _runs(List<MenuStripEntry> entries) => {
    for (final entry in entries)
      ...switch (entry) {
        MenuStripItem(:final id, :final onSelected?) => {id: onSelected},
        MenuStripSubmenu(:final entries) => _runs(entries),
        _ => const <String, VoidCallback>{},
      },
  };

  static List<Object?> _entries(List<MenuStripEntry> entries) => [
    for (final entry in entries)
      switch (entry) {
        MenuStripDivider() => {"type": "divider"},
        MenuStripSubmenu() => {
          "type": "submenu",
          "id": entry.id,
          "label": entry.label,
          "entries": _entries(entry.entries),
        },
        MenuStripItem() => {
          "type": "item",
          "id": entry.id,
          "label": entry.label,
          "enabled": entry.onSelected != null,
          "checked": entry.checked,
          ..._key(entry.shortcut),
        },
      },
  ];

  static Map<String, Object?> _key(MenuSerializableShortcut? shortcut) {
    if (shortcut is! SingleActivator) {
      return {"key": null, "modifiers": <String>[]};
    }
    return {
      "key": _named(shortcut.trigger),
      "modifiers": [
        if (shortcut.meta) "command",
        if (shortcut.shift) "shift",
        if (shortcut.alt) "option",
        if (shortcut.control) "control",
      ],
    };
  }

  // The character AppKit knows the key by.
  static String _named(LogicalKeyboardKey key) {
    final function = key.keyId - LogicalKeyboardKey.f1.keyId;
    // NSF1FunctionKey and those after it.
    if (function >= 0 && function < 12) {
      return String.fromCharCode(0xF704 + function);
    }
    return key.keyLabel.toLowerCase();
  }
}

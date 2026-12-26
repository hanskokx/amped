import "dart:convert";
import "dart:io";
import "dart:ui";

import "package:amped_logging/amped_logging.dart";
import "package:ffi/ffi.dart";
import "package:flutter/foundation.dart";

import "desktop_scale.dart";
import "native/gtk_menu.dart" as gtk;
import "native/macos_bindings.dart" as mac;
import "native/win32_menu.dart" as win32;

/// An entry in a [NativeMenu].
@immutable
class NativeMenuItem {
  const NativeMenuItem({
    required this.label,
    this.onSelected,
    this.checked = false,
    this.mixed = false,
    this.checkable = false,
    this.enabled = true,
    this.shortcut,
    this.icon,
    this.symbol,
    this.live = false,
    this.children = const [],
  }) : card = null,
       separator = false;

  /// A now-playing card: a view with the cover, the track, a progress bar
  /// and the transport buttons, where the menu can show one (the macOS tray
  /// menu). Its buttons call the card's callbacks.
  const NativeMenuItem.card(NativePlayerCard this.card)
    : label = "",
      onSelected = null,
      checked = false,
      mixed = false,
      checkable = false,
      enabled = true,
      shortcut = null,
      icon = null,
      symbol = null,
      live = false,
      children = const [],
      separator = false;

  const NativeMenuItem.separator()
    : label = "",
      onSelected = null,
      checked = false,
      mixed = false,
      checkable = false,
      enabled = false,
      shortcut = null,
      icon = null,
      symbol = null,
      live = false,
      card = null,
      children = const [],
      separator = true;

  final String label;
  final VoidCallback? onSelected;
  final bool checked;

  /// Shown as "-" where the platform has a mixed state (macOS, GTK), for an
  /// option that holds for some of what it covers; as checked elsewhere.
  /// Ignored when [checked].
  final bool mixed;
  final bool checkable;
  final bool enabled;
  final bool separator;

  /// Accelerator text shown at the right edge (display only).
  final String? shortcut;

  /// A picture shown beside the label (PNG bytes), where the menu supports
  /// one. Only the tray menu does.
  final Uint8List? icon;

  /// The name of an SF Symbol drawn in front of the label, in the menu's
  /// colors; "text:2×" draws those characters instead. Only the macOS tray
  /// menu shows one.
  final String? symbol;

  /// The now-playing card this entry shows instead of a label, if any.
  final NativePlayerCard? card;

  /// Whether the label changes while the menu is open (a progress readout).
  /// A tray menu updates such an item in place instead of being rebuilt,
  /// which would close it.
  final bool live;

  /// Submenu entries; an item with children opens a submenu.
  final List<NativeMenuItem> children;
}

/// What a now-playing card in a native menu shows, and what its buttons do.
@immutable
class NativePlayerCard {
  const NativePlayerCard({
    required this.title,
    required this.playing,
    required this.shuffle,
    required this.repeatMode,
    required this.hasTracks,
    required this.elapsedSec,
    required this.onPrevious,
    required this.onTogglePlay,
    required this.onNext,
    required this.onShuffle,
    required this.onRepeat,
    this.subtitle,
    this.artwork,
    this.durationSec,
    this.accent,
    this.showArtwork = true,
    this.showProgress = true,
  });

  /// The track, or what stands in for one when nothing is loaded.
  final String title;

  /// The artist and album line, when there is one.
  final String? subtitle;

  /// The cover as PNG bytes, when there is one.
  final Uint8List? artwork;

  /// Whether the card has room for a cover at all.
  final bool showArtwork;

  /// Whether the card shows how far along the track is.
  final bool showProgress;

  /// Whether a track is playing (the play button then pauses).
  final bool playing;
  final bool shuffle;

  /// 0 for no repeat, 1 to repeat everything, -1 to repeat the track.
  final int repeatMode;

  /// Whether there is anything to play; the transport buttons are off when
  /// there is not.
  final bool hasTracks;
  final int elapsedSec;

  /// The track length, or null when it is not known (a station).
  final int? durationSec;

  /// The color of the play button and the progress bar, as ARGB; the menu's
  /// own text color when null.
  final int? accent;
  final VoidCallback onPrevious;
  final VoidCallback onTogglePlay;
  final VoidCallback onNext;
  final VoidCallback onShuffle;
  final VoidCallback onRepeat;
}

/// Native popup menus (NSMenu on macOS, `TrackPopupMenu` on Windows).
///
/// [show] blocks until the menu closes, like the Win32 menus the classic player
/// used, then runs the chosen item's callback.
abstract final class NativeMenu {
  /// Whether native popup menus are available on this platform.
  static bool get isSupported =>
      Platform.isMacOS || Platform.isWindows || Platform.isLinux;

  /// Shows [items] with the menu's top-left corner at the global
  /// [position]. Returns whether an item was chosen. [opacity] (0 to 1) makes
  /// the menu see-through where the platform allows it (macOS).
  static bool show(
    List<NativeMenuItem> items,
    Offset position, {
    double opacity = 1,
  }) {
    final callbacks = <int, VoidCallback>{};
    _lastId = 0;
    final spec = encode(items, callbacks);
    final int chosen;
    if (Platform.isMacOS) {
      chosen = using((arena) {
        final json = jsonEncode(spec).toNativeUtf8(allocator: arena);
        return mac.wdPopupMenu(
          json,
          position.dx,
          position.dy,
          opacity.clamp(0.0, 1.0),
        );
      });
    } else if (Platform.isWindows) {
      chosen = win32.popupMenu(spec, position);
    } else if (Platform.isLinux) {
      // GTK scales the menu itself; only the position is in its pixels.
      chosen = gtk.popupMenu(spec, position * DesktopScale.factor);
    } else {
      Arcane.log(
        "NativeMenu is not supported on this platform",
        level: Level.warning,
        module: "NativeMenu",
        metadata: {"platform": Platform.operatingSystem},
      );
      return false;
    }
    final callback = callbacks[chosen];
    if (callback == null) return false;
    callback();
    return true;
  }

  /// Draws menus light or dark, or as the system is when [brightness] is null.
  /// On macOS the app's other native parts, such as title bars, follow too. A
  /// Linux tray menu is drawn by the desktop's panel, and follows that.
  static void setBrightness(Brightness? brightness) {
    if (Platform.isWindows) win32.setMenuBrightness(brightness);
    if (Platform.isLinux) gtk.setMenuBrightness(brightness);
    if (Platform.isMacOS) {
      mac.wdSetAppearance(switch (brightness) {
        null => 0,
        Brightness.light => 1,
        Brightness.dark => 2,
      });
    }
  }

  /// Runs [show], which shows a menu made elsewhere and returns when it closes,
  /// with its corners rounded on Windows as [NativeMenu.show] rounds them.
  static void rounded(void Function() show) =>
      Platform.isWindows ? win32.withRoundedMenus(show) : show();

  static int _lastId = 0;

  /// The menu as the native side takes it, with the choices' callbacks in
  /// [callbacks] by the ids it names them with.
  @visibleForTesting
  static List<Map<String, Object?>> encode(
    List<NativeMenuItem> items,
    Map<int, VoidCallback> callbacks,
  ) {
    return [
      for (final item in items)
        if (item.separator)
          {"separator": true}
        else
          {
            "label": item.label,
            "checked": item.checked,
            if (item.mixed && !item.checked) "mixed": true,
            "enabled":
                item.enabled &&
                (item.onSelected != null || item.children.isNotEmpty),
            if (item.shortcut != null) "shortcut": item.shortcut,
            if (item.children.isNotEmpty)
              "items": encode(item.children, callbacks)
            else
              "id": () {
                final id = ++_lastId;
                if (item.onSelected != null) callbacks[id] = item.onSelected!;
                return id;
              }(),
          },
    ];
  }
}

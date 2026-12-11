import "package:amped_tray/amped_tray.dart";
import "package:flutter/foundation.dart" show VoidCallback, visibleForTesting;
import "package:window_dock/window_dock.dart";

import "tray_manager_host.dart";

/// The tray icon and its menu. The menu is kept in step with the app through
/// [refresh] (anything that may have changed) and [refreshLive] (only the
/// readouts at the top that change every second).
class SystemTrayMenu {
  SystemTrayMenu({TrayHost? host})
    : _host = host ?? TrayHost.native() ?? TrayManagerHost();

  static const String _iconAsset =
      "packages/amped_system_tray/assets/icons/amped_tray.png";

  final TrayHost _host;
  bool _started = false;
  String _signature = "";

  /// Whether the system accepted the tray icon, so the windows can be hidden
  /// to it and found again. False before [initialize] and after [dispose].
  bool get available => _started && _host.available;

  Future<void> initialize(
    List<NativeMenuItem> definitions, {
    VoidCallback? onActivate,
  }) async {
    _signature = menuSignature(definitions);
    _started = await _host.start(
      iconAsset: _iconAsset,
      tooltip: "Amped",
      items: definitions,
      onActivate: onActivate,
    );
  }

  /// The labels, pictures and symbols of [items] and their children, which
  /// change when skins are installed or removed, when the skin has other color
  /// themes and when the track changes. The label of a live item is left out:
  /// it is updated in place.
  @visibleForTesting
  static String menuSignature(List<NativeMenuItem> items) => [
    for (final item in items)
      if (item.separator)
        "-"
      else if (item.card != null)
        // Its text updates in place; what changes its shape or picture
        // rebuilds the menu.
        "card#${item.card!.artwork.hashCode}/${item.card!.accent}"
            "/${item.card!.showArtwork}/${item.card!.showProgress}"
      else
        [
          item.live ? "" : item.label,
          if (item.icon != null) "#${item.icon.hashCode}",
          if (item.symbol != null) "~${item.symbol}",
          "(${menuSignature(item.children)})",
        ].join(),
  ].join("|");

  /// Brings the menu up to date: rebuilt when what it lists changed, updated
  /// in place otherwise.
  void refresh(List<NativeMenuItem> definitions) {
    if (!_started) return;
    final signature = menuSignature(definitions);
    if (signature != _signature) {
      _signature = signature;
      _host.setMenu(definitions);
    } else {
      _host.update(definitions);
    }
  }

  /// Updates the live items among the first of the menu's entries, [head], in
  /// place. This is cheap enough to run every second, unlike [refresh].
  void refreshLive(List<NativeMenuItem> head) {
    if (_started) _host.update(head, partial: true);
  }

  void dispose() {
    _started = false;
    _host.dispose();
  }
}

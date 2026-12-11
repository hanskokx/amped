import "dart:async";

import "package:amped_skin/amped_skin.dart";
import "package:amped_system_tray/amped_system_tray.dart";
import "package:flutter/foundation.dart" show VoidCallback;
import "package:window_dock/window_dock.dart";

import "amped_menus.dart";
import "tray_popup.dart";
import "window_hosts.dart";

/// What the tray asks of the app: its menus, built from the shell, and the
/// windows it hides and shows.
class ShellTrayHost implements TrayControllerHost {
  ShellTrayHost(this._shell, {required this.onChanged});

  final TrayShell _shell;

  /// What is derived from the tray (the taskbar, the notifier, the video
  /// window) is worked out again.
  final VoidCallback onChanged;

  @override
  List<NativeMenuItem> buildMenu() => AmpedMenus.dock(_shell);

  @override
  List<NativeMenuItem> buildLiveItems() => AmpedMenus.miniPlayer(_shell);

  @override
  void openPopup() {
    final card = AmpedMenus.miniPlayerCard(_shell);
    if (card == null) return;
    unawaited(
      _shell.trayPopup.toggle(height: TrayPopupView.heightFor(card)),
    );
  }

  @override
  void hideWindows() {
    for (final window in _shell.dialogManager.windows.values) {
      NativeWindow.of(window).hide();
    }
  }

  @override
  void showWindows() {
    for (final window in _shell.dialogManager.windows.values) {
      NativeWindow.of(window).show();
    }
  }

  @override
  void showMainWindow() => _shell.windowOpenness.setOpen(SkinWindow.main, true);

  @override
  void activateApplication() => _shell.skinnedWindows.activate();

  @override
  void changed() => onChanged();
}

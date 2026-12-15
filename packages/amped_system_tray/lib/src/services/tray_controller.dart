import "dart:async";
import "dart:io";

import "package:amped_tray/amped_tray.dart" show TrayHost;
import "package:flutter/foundation.dart";
import "package:flutter/services.dart";
import "package:window_dock/window_dock.dart";

import "../bloc/system_tray_bloc.dart";
import "../classes/tray_mini_player_prefs.dart";
import "../classes/tray_mode.dart";
import "../hosts/linux_tray_host.dart";
import "../hosts/system_tray_menu.dart";

/// What the tray asks of the app: its menus, and the windows it hides and
/// brings back.
abstract interface class TrayControllerHost {
  /// The tray menu's items, as they are now.
  List<NativeMenuItem> buildMenu();

  /// The mini-player rows at the top of the menu, which change every second.
  List<NativeMenuItem> buildLiveItems();

  /// A click on the tray icon: opens or closes the mini-player popup.
  void openPopup();

  /// Hides every window but the notifier.
  void hideWindows();

  /// Shows the hidden windows again.
  void showWindows();

  /// Puts the main window in front, open.
  void showMainWindow();

  /// Brings the app to the front of the desktop.
  void activateApplication();

  /// What the app derives from the tray has changed (the taskbar, the video
  /// window, the notifier).
  void changed();
}

/// The tray's runtime: whether its icon is there, whether the windows are
/// hidden to it, and the menu that is kept in step with playback. How the
/// user wants it is in the [SystemTrayBloc].
class TrayController extends ChangeNotifier {
  TrayController({
    required this.bloc,
    required this._host,
    required this._channel,
    @visibleForTesting this._trayHost,
  });

  final SystemTrayBloc bloc;
  final TrayControllerHost _host;
  final MethodChannel _channel;
  final TrayHost? _trayHost;

  SystemTrayMenu? _menu;
  bool _starting = false;
  bool _hidden = false;
  String _key = "";
  int _elapsed = -1;

  TrayMode get mode => bloc.state.mode;

  /// What the tray menu's mini-player shows.
  TrayMiniPlayerPrefs get miniPlayer => bloc.state.miniPlayer;

  /// Whether the windows are hidden to the tray: the app runs on, with its
  /// tray icon as the only way back.
  bool get hidden => _hidden;

  /// Whether the tray is in use, and so closing the main window hides the
  /// windows rather than quitting. False when the user turned the tray off,
  /// and when the system did not give an icon: nothing could bring the
  /// windows back then.
  bool get active => mode.usesTray && (_menu?.available ?? false);

  /// Whether the desktop has no tray for the icon, though the user wants one.
  bool get missing => bloc.state.missing && mode.usesTray;

  /// Whether the windows stay off the taskbar (Windows and Linux; macOS has
  /// the Dock icon instead). Only while a tray icon is there to stand in.
  bool get skipTaskbar => !Platform.isMacOS && mode.hidesDock && active;

  /// Puts the icon up, when the mode asks for one and the desktop has a tray.
  Future<void> initialize() async {
    if (!Platform.isLinux && !Platform.isMacOS && !Platform.isWindows) return;
    if (!mode.usesTray || _menu != null || _starting) return;
    _starting = true;
    try {
      // A Linux desktop may have no tray at all (GNOME without its
      // extension): an icon made there is never seen.
      // A tray host given by a test stands in for the desktop's.
      final isMissing =
          Platform.isLinux &&
          _trayHost == null &&
          !await linuxTrayHostAvailable();
      if (isMissing != bloc.state.missing) {
        bloc.add(SystemTrayMissingChanged(missing: isMissing));
        notifyListeners();
      }
      // The mode may have changed while the bus was asked.
      if (isMissing || !mode.usesTray || _menu != null) return;
      final menu = _menu = SystemTrayMenu(host: _trayHost);
      await menu.initialize(_host.buildMenu(), onActivate: _host.openPopup);
      // The mode may have been turned off while the icon was being made.
      if (!mode.usesTray) {
        menu.dispose();
        _menu = null;
        return;
      }
    } finally {
      _starting = false;
    }
    await _applyDockIcon();
    _host.changed();
  }

  /// Switches the tray mode, saving it. Turning the tray off, or switching
  /// to a mode that cannot use it, brings the windows back first: the user
  /// would have no way to reach them, and closing the main window quits
  /// from then on.
  Future<void> setMode(TrayMode value) async {
    if (value == mode) return;
    bloc.add(SystemTrayModeChanged(value));
    await bloc.stream.firstWhere((state) => state.mode == value);
    if (value.usesTray) {
      await initialize();
    } else {
      showFromTray();
      _menu?.dispose();
      _menu = null;
    }
    if (!active) showFromTray();
    await _applyDockIcon();
    _host.changed();
    notifyListeners();
  }

  /// Changes what the tray menu's mini-player shows and remembers it.
  Future<void> setMiniPlayer(TrayMiniPlayerPrefs value) async {
    if (value == miniPlayer) return;
    bloc.add(SystemTrayMiniPlayerChanged(value));
    await bloc.stream.firstWhere((state) => state.miniPlayer == value);
    refresh();
    notifyListeners();
  }

  /// Hides every window but the notifier, leaving the app running in the
  /// tray.
  void hideToTray() {
    if (_hidden || !active) return;
    _hidden = true;
    unawaited(_tellRunnerHidden());
    _host.hideWindows();
    _host.changed();
    notifyListeners();
  }

  /// Brings the windows back from the tray, with the main window in front.
  void showFromTray() {
    if (!_hidden) return;
    _hidden = false;
    unawaited(_tellRunnerHidden());
    _host.showWindows();
    _host.showMainWindow();
    _host.changed();
    _host.activateApplication();
    notifyListeners();
  }

  /// Hides the windows to the tray, or brings them back.
  void toggleWindows() => _hidden ? showFromTray() : hideToTray();

  /// Brings the tray menu up to date with the app.
  void refresh() => _menu?.refresh(_host.buildMenu());

  /// Keeps the mini-player in step with playback: a new menu when [key],
  /// what it shows, changes, and only its progress readout every second.
  void follow({required String key, required int elapsedSec}) {
    final menu = _menu;
    if (menu == null) return;
    if (key != _key) {
      _key = key;
      _elapsed = elapsedSec;
      refresh();
    } else if (elapsedSec != _elapsed) {
      _elapsed = elapsedSec;
      menu.refreshLive(_host.buildLiveItems());
    }
  }

  /// Shows or hides the Dock icon (macOS) to match the tray mode. It is only
  /// hidden while a tray icon is there to stand in for it.
  Future<void> _applyDockIcon() async {
    if (!Platform.isMacOS) return;
    try {
      await _channel.invokeMethod("setDockIconVisible", {
        "visible": !(mode.hidesDock && active),
      });
    } on MissingPluginException {
      // Before the runner has set up its channel.
    }
  }

  /// Tells the macOS runner whether the windows are hidden to the tray, so a
  /// click on the Dock icon brings them back.
  Future<void> _tellRunnerHidden() async {
    if (!Platform.isMacOS) return;
    try {
      await _channel.invokeMethod("setHiddenToTray", {"hidden": _hidden});
    } on MissingPluginException {
      // Before the runner has set up its channel.
    }
  }

  @override
  void dispose() {
    _menu?.dispose();
    super.dispose();
  }
}

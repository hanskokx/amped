import "dart:ui" show Size;

import "package:amped_skin/amped_skin.dart";
import "package:amped_skins/amped_skins.dart";
import "package:window_dock/window_dock.dart";

import "../player/player_state.dart";
import "file_actions.dart";
import "window_geometry.dart";
import "window_state.dart";

/// Creates the skinned windows and looks after them: their native flags, the
/// window that has the focus and the player's own window.
class SkinnedWindows {
  SkinnedWindows({
    required this.player,
    required this.windowState,
    required this.dock,
    required this.geometry,
    required this.files,
    required this._skin,
    required this._title,
    required this._isOpen,
    required this._closeRequested,
    required this._changed,
    required this._minimizedChanged,
    NativeWindow Function(AppWindowController)? nativeOf,
    AppWindowController Function({
      required Size size,
      String? title,
      AppWindowDelegate? delegate,
    })?
    createWindow,
  }) : _nativeOf = nativeOf ?? NativeWindow.of,
       _createWindow = createWindow ?? AppWindowController.new;

  final PlayerState player;
  final WindowState windowState;
  final DockManager<SkinWindow> dock;
  final WindowGeometry geometry;
  final FileActions files;
  final Skin Function() _skin;

  /// The title the window gets, from its skin and language.
  final String Function(SkinWindow window) _title;
  final bool Function(SkinWindow window) _isOpen;

  /// The user asked to close [window].
  final void Function(SkinWindow window) _closeRequested;
  final void Function() _changed;

  /// The player was minimized or restored.
  final void Function() _minimizedChanged;

  /// How native windows are made and reached: the real ones unless a test
  /// gives its own.
  final NativeWindow Function(AppWindowController) _nativeOf;
  final AppWindowController Function({
    required Size size,
    String? title,
    AppWindowDelegate? delegate,
  })
  _createWindow;

  /// Makes the native window of [window], registers it with the dock, and
  /// applies its skin's flags and shape.
  void create(SkinWindow window) {
    final size = windowState.scaled(window);
    final controller = _createWindow(
      size: size,
      title: _title(window),
      delegate: _SkinnedWindowDelegate(window, _closeRequested),
    );
    windowState.controllers[window] = controller;
    if (window == SkinWindow.main) _followMinimized(controller);
    final native = _nativeOf(controller)..configure(transparent: true);
    final notifier = window == SkinWindow.notifier;
    native.setAlwaysOnTop(notifier || staysOnTop(window));
    if (!notifier) {
      files.acceptDrops(controller, playDropped: window == SkinWindow.main);
    }
    dock.register(
      window,
      rect: windowState.initialPosition(window, size) & size,
      window: native,
    );
    applyLayoutFlags(window);
    geometry.applyShapes();
    if (notifier) geometry.placeNotifier();
    _changed();
  }

  /// Reports a change of [isMinimized], however it came about: a skin's
  /// button, a shortcut, the Dock or the taskbar.
  void _followMinimized(AppWindowController main) {
    var minimized = false;
    main.addListener(() {
      if (main.isMinimized == minimized) return;
      minimized = main.isMinimized;
      _minimizedChanged();
    });
  }

  /// Whether the layout [window] shows has the flag [name] on (`ontop="1"`).
  bool layoutFlag(SkinWindow window, String name) =>
      _skin().modern?.layout(window)?.root[name]?.trim() == "1";

  /// Whether [window] floats above other windows: all do with Always on
  /// top, the Video window also on its own, and a modern skin's layout may
  /// ask for it.
  bool staysOnTop(SkinWindow window) =>
      player.alwaysOnTop ||
      (window == SkinWindow.video && player.videoAlwaysOnTop) ||
      layoutFlag(window, "ontop");

  /// The window flags of a modern layout: `nodock` keeps the window out of
  /// docking, `noactivation` keeps a click from giving it the focus, and
  /// `ontop` keeps it above the others. (`noparent`, `appbar`, `forcealpha`,
  /// `indesktop` and `osframe` have no meaning for these windows.)
  void applyLayoutFlags(SkinWindow window) {
    if (window == SkinWindow.notifier) return;
    final layout = _skin().modern?.layout(window);
    if (layout == null) return;
    dock.setDockable(window, !layoutFlag(window, "nodock"));
    dock.setSnapPoints(window, [
      for (final point in layout.snapPoints)
        DockSnapPoint(point.id, point.at(layout.windowSize) * player.uiScale),
    ]);
    dock
        .nativeWindowOf(window)
        ?.setActivatable(!layoutFlag(window, "noactivation"));
  }

  /// Ctrl+Tab (`NEXT_WINDOW`): focuses the next open window.
  void focusNext() {
    final open = [
      for (final window in SkinWindow.values)
        if (window != SkinWindow.notifier &&
            _isOpen(window) &&
            windowState.controllers.containsKey(window))
          window,
    ];
    if (open.length < 2) return;
    final active = open.indexWhere(
      (w) => windowState.controllers[w]!.isActivated,
    );
    final next = open[(active + 1) % open.length];
    dock.nativeWindowOf(next)?.focus();
  }

  /// Whether the player is minimized (`System.isMinimized`).
  bool get isMinimized =>
      windowState.controllers[SkinWindow.main]?.isMinimized ?? false;

  /// Brings the player back to the front, restored if it was minimized
  /// (`System.restoreApplication`, `activateApplication`).
  void activate() {
    final main = windowState.controllers[SkinWindow.main];
    if (main == null) return;
    if (main.isMinimized) main.setMinimized(false);
    main.activate();
  }

  /// Minimizes the main window (`ShowWindow(SW_MINIMIZE)`).
  void minimize() => dock.nativeWindowOf(SkinWindow.main)?.minimize();
}

class _SkinnedWindowDelegate with AppWindowDelegate {
  _SkinnedWindowDelegate(this.window, this.onClose);

  final SkinWindow window;
  final void Function(SkinWindow window) onClose;

  @override
  void onWindowCloseRequested(AppWindowController controller) =>
      onClose(window);
}

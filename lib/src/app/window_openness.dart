import "dart:async";

import "package:amped_notifications/amped_notifications.dart";
import "package:amped_skin/amped_skin.dart";
import "package:amped_skins/amped_skins.dart";
import "package:amped_storage/amped_storage.dart";
import "package:amped_wasabi/amped_wasabi.dart";
import "package:flutter/foundation.dart" show VoidCallback;
import "package:flutter/services.dart" show HardwareKeyboard;

import "../player/player_state.dart";
import "modern_video.dart";
import "vis_controller.dart";

/// Which of the player's windows are open, and how each one is opened and
/// closed. It depends on the skin: a modern skin may build the equalizer, the
/// playlist, the library, the video or the visualization into its own main
/// window, or draw the main window over another; the player then opens no
/// window of that kind, and what the skin shows is shown or hidden through
/// its scripts instead.
class WindowOpenness {
  WindowOpenness({
    required this._store,
    required this.player,
    required this.modernVideo,
    required this.visualization,
    required this.notifications,
    required this._skin,
    required this._scripts,
    required this._playerChanged,
    required this._menusChanged,
    this._thingerOpen,
  });

  final KeyValueStore _store;
  final PlayerState player;
  final ModernVideo modernVideo;
  final VisController visualization;
  final NotificationsBloc notifications;

  final Skin Function() _skin;
  final WasabiScriptRuntime? Function() _scripts;
  final VoidCallback _playerChanged;

  /// The tray and the menu bar follow what is open.
  final VoidCallback _menusChanged;

  /// Whether the Thinger was left open, or null to follow the skin's
  /// `default_visible`.
  bool? _thingerOpen;

  static const thingerOpenKey = "amped.thinger_open";

  /// Whether the skin's scripts draw its main window over another window
  /// (the Apple-styled skin's player is a frame over its playlist editor): that window
  /// is the one on screen and the main window has none of its own.
  bool get mainIsCompanion =>
      _skin() is ModernSkin &&
      (_scripts()?.isCompanionContainer("main") ?? false);

  /// The component ("pl", "ml", "video", "vis") the modern skin shows inside
  /// its own main window in place of [window], or null: the player has no
  /// window of its own for it then.
  String? _embeddedComponent(SkinWindow window) {
    final data = _skin().wasabi;
    if (data == null || _skin().modern?.container(window) != null) return null;
    final name = switch (window) {
      SkinWindow.pl => "pl",
      SkinWindow.library => "ml",
      SkinWindow.video => "video",
      SkinWindow.vis => "vis",
      _ => null,
    };
    if (name == null || data.embeddedComponents(name).isEmpty) return null;
    return name;
  }

  /// Whether the modern skin has what [window] shows built into its own main
  /// window (its equalizer's sliders, its playlist, library, video or
  /// visualization): then the player opens no window of that kind.
  bool skinEmbeds(SkinWindow window) {
    if (window == SkinWindow.eq) {
      final data = _skin().wasabi;
      return data != null &&
          _skin().modern?.container(SkinWindow.eq) == null &&
          data.hasBuiltInEq;
    }
    return _embeddedComponent(window) != null;
  }

  bool isOpen(SkinWindow window) => switch (window) {
    SkinWindow.eq when skinEmbeds(window) => true,
    SkinWindow.main => player.mainOpen && !mainIsCompanion,
    _ when _embeddedComponent(window) != null =>
      _scripts()?.isEmbeddedComponentShown(_embeddedComponent(window)!) ??
          false,
    SkinWindow.pl when mainIsCompanion => player.mainOpen,
    SkinWindow.eq when skinShowsEq =>
      _scripts()?.configAttribute(_skinEqOption) == "1",
    SkinWindow.eq => player.eqOpen,
    SkinWindow.pl => player.plOpen,
    // A skin showing the video in another window (Amped Modern's
    // drawer) has it instead of the Video window.
    SkinWindow.video => modernVideo.windowShows,
    SkinWindow.library => player.libraryOpen,
    SkinWindow.thinger => switch (_skin().modern?.container(
      SkinWindow.thinger,
    )) {
      final container? => _thingerOpen ?? container.defaultVisible,
      null => false,
    },
    // A skin showing it in another window (Amped Modern's drawer) has
    // it instead of its own window.
    SkinWindow.vis => visualization.isOpen,
    SkinWindow.albumArt => player.albumArtOpen,
    SkinWindow.notifier => notifications.windowShows(
      skinShown: notifierShown,
    ),
    _ => switch (_skin().modern?.container(window)) {
      final container? => _skin().modern?.isExtraOpen(container) ?? false,
      null => false,
    },
  };

  /// Whether the skin's scripts have the notifier showing, and the layout
  /// of its container they chose (`Layout.show`).
  bool notifierShown = false;

  /// The skin option Amped Modern shows its equalizer with: a tab of the
  /// main window's config drawer (`attribs.m`, `configtabs.m`). The classic player lists
  /// it in the Windows menu as "Equalizer" (`localizeSkinWindowName`).
  static const _skinEqOption = "Equalizer\tAlt+G";

  /// Whether the active modern skin shows the equalizer itself, in place of
  /// an equalizer window: it has no `eq` container, and its scripts made
  /// the [_skinEqOption] option (or are still loading).
  bool get skinShowsEq {
    if (_skin() is! ModernSkin ||
        _skin().modern?.container(SkinWindow.eq) != null) {
      return false;
    }
    final scripts = _scripts();
    return scripts == null || scripts.hasConfigAttribute(_skinEqOption);
  }

  /// [isOpen] for the equalizer as of the last scripts change, while the
  /// skin shows it itself.
  bool? _skinEqOpen;

  /// Whether [window] is open as a window of its own (the equalizer may be
  /// part of the skin's main window instead).
  bool hasOpenWindow(SkinWindow window) =>
      !(window == SkinWindow.eq && skinShowsEq) &&
      !skinEmbeds(window) &&
      !(window == SkinWindow.vis && visInSlotsOnly) &&
      isOpen(window);

  /// Whether the modern skin's visualization window is only a placeholder.
  bool get visInSlotsOnly =>
      _skin().modern?.container(SkinWindow.vis)?.isPlaceholder ?? false;

  /// The skin opened or closed its equalizer (through the menus, or the
  /// user clicking its drawer): the menus follow, and so does the equalizer
  /// window, so a classic skin shows it if the skin's equalizer was open.
  void followSkinEq() {
    final eqOpen = _scripts() != null && skinShowsEq
        ? isOpen(SkinWindow.eq)
        : null;
    if (eqOpen == _skinEqOpen) return;
    _skinEqOpen = eqOpen;
    if (eqOpen != null) player.setEqOpen(eqOpen);
    _menusChanged();
  }

  /// Opens [window] if it is closed, closes it if it is open.
  void toggle(SkinWindow window) => setOpen(window, !isOpen(window));

  void setOpen(SkinWindow window, bool open) {
    // What the skin shows inside its own window is shown or hidden there.
    if (skinEmbeds(window)) {
      final name = _embeddedComponent(window);
      if (name != null) _scripts()?.setEmbeddedComponent(name, open);
      _playerChanged();
      return;
    }
    switch (window) {
      case SkinWindow.main:
        player.setMainOpen(open);
      case SkinWindow.eq when skinShowsEq:
        _scripts()?.setConfigAttribute(_skinEqOption, open ? "1" : "0");
      case SkinWindow.eq:
        player.setEqOpen(open);
      case SkinWindow.pl:
        player.setPlOpen(open);
      case SkinWindow.video:
        // Closing it stops a playing video unless Shift is held or the
        // Video options say otherwise (`HideVideoWindow(1)`).
        open
            ? player.setVideoOpen(true)
            : player.closeVideoWindow(
                keepPlaying: HardwareKeyboard.instance.isShiftPressed,
              );
      case SkinWindow.library:
        player.setLibraryOpen(open);
      case SkinWindow.vis:
        // Closing the window ends the visualization.
        visualization.setRunning(open);
      case SkinWindow.albumArt:
        player.setAlbumArtOpen(open);
      case SkinWindow.notifier:
        notifierShown = open;
        if (!open) notifications.add(const NotificationsHidden());
        _playerChanged();
      case SkinWindow.thinger:
        _thingerOpen = open;
        unawaited(_store.setBool(thingerOpenKey, open));
        _playerChanged();
      default:
        final container = _skin().modern?.container(window);
        if (container == null) return;
        if (_skin().modern?.setExtraOpen(container, open) ?? false) {
          _scripts()?.containerVisibilityChanged(container.id, open);
        }
        _playerChanged();
    }
  }
}

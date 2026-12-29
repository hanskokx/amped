import "dart:async";
import "dart:ui";

import "package:amped_classic_skin/amped_classic_skin.dart";
import "package:amped_skin/amped_skin.dart";
import "package:amped_skins/amped_skins.dart";
import "package:amped_storage/amped_storage.dart";

import "../player/player_state.dart";

/// The state of the player's windows on a phone: which are open, which are
/// shaded, how big the ones the screen sizes are, and the shape a skin cuts
/// each to. The classic windows ask about it through the shell.
class MobileWindowState {
  MobileWindowState({
    required this.player,
    required this.skins,
    required this._store,
    required this._changed,
  });

  final PlayerState player;
  final SkinManager skins;
  final KeyValueStore _store;
  final VoidCallback _changed;

  /// The unscaled sizes of the windows whose places the screen sets.
  Size playlistSize = SkinWindow.pl.defaultSize;
  Size visSize = SkinWindow.vis.defaultSize;
  Size albumArtSize = SkinWindow.albumArt.defaultSize;
  Size librarySize = SkinWindow.library.defaultSize;
  Size videoSize = SkinWindow.video.defaultSize;

  static const _libraryOpenKey = "amped.mobile_library_open";
  static const _visOpenKey = "amped.mobile_vis_open";

  /// Whether the Media Library's window is open.
  bool get libraryOpen => _libraryOpen;
  bool _libraryOpen = false;

  /// Whether the visualizer's window was opened. Only the user opens it.
  bool get visOpen => _visOpen;
  bool _visOpen = false;

  ClassicSkinData? get _skin => skins.current.classicData;

  void setLibraryOpen(bool value) {
    if (_libraryOpen == value) return;
    _libraryOpen = value;
    _changed();
    unawaited(_store.setBool(_libraryOpenKey, value));
  }

  void setVisOpen(bool value) {
    if (_visOpen == value) return;
    _visOpen = value;
    _changed();
    unawaited(_store.setBool(_visOpenKey, value));
  }

  /// Loads which of the app's own windows were open.
  Future<void> load() async {
    _libraryOpen = _store.getBool(_libraryOpenKey) ?? false;
    _visOpen = _store.getBool(_visOpenKey) ?? false;
  }

  Future<void> loadVisOpen() async {
    _visOpen = _store.getBool(_visOpenKey) ?? false;
  }

  /// Whether [window] is in windowshade mode.
  bool isShaded(SkinWindow window) => switch (window) {
    SkinWindow.main => player.windowShade,
    SkinWindow.eq => player.eqShade,
    SkinWindow.pl => player.plShade,
    _ => false,
  };

  /// The shape the skin cuts [window] to (`region.txt`), in skin pixels, or
  /// null when it is a plain rectangle.
  Path? windowShape(SkinWindow window) {
    final key = skins.current.regionKey(window);
    return key == null ? null : _skin?.region(key);
  }

  /// Shades or unshades [window].
  void toggleShade(SkinWindow window) {
    switch (window) {
      case SkinWindow.main:
        player.toggleWindowShade();
      case SkinWindow.eq:
        player.toggleEqShade();
      case SkinWindow.pl:
        player.togglePlShade();
      default:
        break;
    }
  }

  Size baseSize(SkinWindow window) {
    final full = fullSize(window);
    return isShaded(window) ? Size(full.width, SkinWindow.shadeHeight) : full;
  }

  Size fullSize(SkinWindow window) => switch (window) {
    SkinWindow.main => _skin?.mainSize ?? window.defaultSize,
    SkinWindow.pl => playlistSize,
    SkinWindow.vis => visSize,
    SkinWindow.albumArt => albumArtSize,
    SkinWindow.library => librarySize,
    SkinWindow.video => videoSize,
    _ => window.defaultSize,
  };

  void setOpen(SkinWindow window, bool open) {
    switch (window) {
      case SkinWindow.eq:
        player.setEqOpen(open);
      case SkinWindow.pl:
        player.setPlOpen(open);
      case SkinWindow.vis:
        setVisOpen(open);
      case SkinWindow.albumArt:
        player.setAlbumArtOpen(open);
      case SkinWindow.library:
        setLibraryOpen(open);
      case SkinWindow.video:
        // Closing it may stop the video, as on a computer.
        open ? player.setVideoOpen(true) : player.closeVideoWindow();
      default:
        // The main window stays, and there are no other windows.
        break;
    }
  }

  bool isWindowVisible(SkinWindow window) => switch (window) {
    SkinWindow.main => true,
    SkinWindow.eq => player.eqOpen,
    SkinWindow.pl => player.plOpen,
    SkinWindow.vis => visOpen,
    SkinWindow.albumArt => player.albumArtOpen,
    SkinWindow.library => libraryOpen,
    SkinWindow.video => player.videoOpen,
    _ => false,
  };

  void toggle(SkinWindow window) => setOpen(window, !isWindowVisible(window));
}

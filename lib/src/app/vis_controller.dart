import "dart:async";

import "package:amped_skin/amped_skin.dart";
import "package:amped_visualization/amped_visualization.dart";
import "package:amped_wasabi/amped_wasabi.dart";
import "package:window_dock/window_dock.dart";

import "../common/amped_dialog.dart";
import "dialog_manager.dart";

/// Where the visualization runs: in its skinned window, filling the screen
/// in a dialog of its own, or in a slot of a modern skin's window.
class VisController {
  VisController({
    required this.vis,
    required this.dialogs,
    required this.dock,
    required this._scripts,
    required this._slotsOnly,
    required this.playerChanged,
    required this._detached,
    required this._reattach,
    required this._idleVideoSlot,
    required this._showOverVideo,
    NativeWindow Function(AppWindowController)? nativeOf,
  }) : _nativeOf = nativeOf ?? NativeWindow.of;

  /// How a native window is reached: the real one unless a test gives its
  /// own.
  final NativeWindow Function(AppWindowController) _nativeOf;

  final VisHost vis;
  final DialogManager dialogs;
  final DockManager<SkinWindow> dock;
  final WasabiScriptRuntime? Function() _scripts;

  /// Whether the skin has no visualization window of its own, only slots in
  /// its other windows (ClassicPro's VIS tab).
  final bool Function() _slotsOnly;

  /// Whether the skin's option gives the visualization a window of its own
  /// (Amped Modern's Detach Vis Window), and how to turn that off.
  final bool Function() _detached;
  final void Function() _reattach;

  /// How long a detached visualization may show nowhere before it is
  /// attached again: the skin stops it in its slot a moment before it asks
  /// for the window.
  static const Duration reattachDelay = Duration(milliseconds: 500);

  Timer? _reattachTimer;

  /// Whether a skin's slot shows the video with none to play, and how to
  /// ask the skin for the visualization there instead.
  final bool Function() _idleVideoSlot;
  final void Function() _showOverVideo;

  /// Whether it was attached again and has yet to be back in a slot.
  bool _wantsSlot = false;

  /// The player changed in a way that needs the windows brought up to date.
  final void Function() playerChanged;

  /// How many modern skin windows show the visualization in a slot of
  /// their own (a `guid:avs` windowholder outside the vis container).
  int _slots = 0;

  /// Whether the plug-in runs on once the last slot is gone, because the
  /// skin is taking it elsewhere. Otherwise closing the slot closes it.
  bool _outlivesSlot = false;

  /// Whether the visualization's own skinned window is the one showing it. A
  /// skin showing it in another window (Amped Modern's drawer) has it
  /// instead of its own window.
  bool get windowShows =>
      vis.isRunning && !vis.fullscreen && _slots == 0 && !_slotsOnly();

  /// Whether the visualization counts as open: its own window shows, or,
  /// for a skin that has only slots for it, the plug-in runs.
  bool get isOpen => _slotsOnly() ? vis.isRunning : windowShows;

  /// The visualization started, stopped or changed mode.
  ///
  /// Shows a running visualization in its skinned window, or fills the
  /// screen with it in fullscreen mode, and closes both when it stops.
  void changed() {
    followDetached();
    // The skinned window follows `isOpen(SkinWindow.vis)`.
    playerChanged();
    final open = dialogs.windows.containsKey(AmpedDialog.vis);
    final wantFullscreen = vis.isRunning && vis.fullscreen;
    if (wantFullscreen && !open) {
      dialogs.open(AmpedDialog.vis);
      final controller = dialogs.windows[AmpedDialog.vis];
      if (controller == null) return;
      final native = _nativeOf(controller)
        ..configure()
        ..setFullscreen(true);
      vis.topInset = native.safeAreaTop;
      native.focus();
    } else if (!wantFullscreen && open) {
      final controller = dialogs.windows[AmpedDialog.vis];
      if (controller != null) _nativeOf(controller).setFullscreen(false);
      dialogs.close(AmpedDialog.vis);
      if (vis.isRunning) dock.nativeWindowOf(SkinWindow.vis)?.focus();
    }
  }

  /// Attaches a detached visualization again once it has stayed closed:
  /// left detached, the skin keeps it out of its drawer, with nothing on
  /// screen to attach it from. Called when it or the skin's options change.
  void followDetached() {
    if (vis.isRunning || !_detached()) {
      _reattachTimer?.cancel();
      _reattachTimer = null;
      return;
    }
    _reattachTimer ??= Timer(reattachDelay, () {
      _reattachTimer = null;
      if (vis.isRunning || !_detached()) return;
      _reattach();
      _wantsSlot = true;
      takeVideoSlot();
    });
  }

  /// After reattaching, the skin still remembers showing the video (all it
  /// could show while detached): with no video to play, asks it for the
  /// visualization instead, now or when it next shows the video. The skin
  /// does this itself only when its Reattach button moves a window that is
  /// still open.
  void takeVideoSlot() {
    if (!_wantsSlot || !_idleVideoSlot()) return;
    _wantsSlot = false;
    _showOverVideo();
  }

  /// Drops a pending reattaching.
  void dispose() => _reattachTimer?.cancel();

  /// A skin window put the visualization in its slot (Amped Modern's
  /// drawer, opened for vis): the plug-in runs there, starting if needed,
  /// and its own window closes.
  void attachSlot() {
    _slots++;
    _outlivesSlot = false;
    _wantsSlot = false;
    if (_slots == 1 && !vis.isRunning) vis.start();
    changed();
  }

  /// The slot went away (the drawer closed): the plug-in stops, however it
  /// was started, as the original closes the window a holder hides. It runs
  /// on only when the skin is taking it elsewhere and has somewhere to.
  void detachSlot() {
    if (_slots == 0) return;
    _slots--;
    if (_slots == 0) {
      final keep = _outlivesSlot && !_slotsOnly();
      _outlivesSlot = false;
      if (!keep) vis.stop();
    }
    changed();
  }

  /// Starts or stops the visualization, unless the skin's scripts take
  /// that over (`System.onGetCancelComponent`): Amped Modern opens its
  /// drawer for it, where a slot then runs it, unless its Detach
  /// Visualizer option gave it a window of its own.
  void setRunning(bool run) {
    // A plug-in running with nowhere to show asks the skin again.
    final unseen = _slotsOnly() && _slots == 0;
    if (run == vis.isRunning && !(run && unseen)) return;
    final scripts = _scripts();
    if (scripts != null &&
        scripts.cancelsComponent(wasabiVisGuid, goingVisible: run)) {
      return;
    }
    run ? vis.start() : vis.stop();
  }

  /// A skin's scripts show the visualization (`System.showWindow`), as
  /// Amped Modern does when it detaches it from its drawer: it runs on,
  /// and gets its own window once no slot holds it.
  void showComponent() {
    // A slot still holding it may go only after this.
    _outlivesSlot = _slots > 0;
    if (vis.isRunning) {
      changed();
    } else {
      vis.start();
    }
  }

  /// A new skin is about to take over: a plug-in in the old one's slot runs
  /// on, for the new skin to show.
  void skinChanging() {
    _outlivesSlot = _slots > 0;
    _wantsSlot = false;
  }
}

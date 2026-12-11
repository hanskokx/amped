import "dart:async";

import "package:amped_vis_studio/amped_vis_studio.dart" show StudioController;

import "../common/amped_dialog.dart";
import "dialog_manager.dart";

/// How the app ends: it waits while the visualizer studio has unsaved work,
/// and otherwise saves what it keeps and exits.
class QuitSequence {
  QuitSequence({
    required this.dialogs,
    required this._studio,
    required this._save,
    required this._exit,
  });

  final DialogManager dialogs;
  final StudioController? Function() _studio;

  /// Saves the window layout, the playlist and the like, before the exit.
  final Future<void> Function() _save;

  /// Ends the process.
  final void Function() _exit;

  /// Whether the studio's unsaved changes were answered for the quit.
  bool _confirmed = false;

  /// Whether quitting must wait: the studio has unsaved changes, which it is
  /// then brought forward to ask about, quitting once that is answered.
  bool hold() {
    final studio = _studio();
    if (_confirmed || studio == null || !studio.hasUnsaved) return false;
    dialogs.open(AmpedDialog.visStudio);
    unawaited(() async {
      if (!await studio.confirmLeaving()) return;
      _confirmed = true;
      await quit();
    }());
    return true;
  }

  /// Saves what the app keeps, and quits, unless it must [hold] first.
  Future<void> quit() async {
    if (hold()) return;
    await _save();
    _exit();
  }
}

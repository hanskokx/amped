import "dart:async";

import "package:amped_logging/amped_logging.dart";
import "package:amped_vis_studio/amped_vis_studio.dart" show StudioController;

import "../common/amped_dialog.dart";
import "dialog_manager.dart";
import "skin_studio.dart";

/// How the app ends: it waits while a studio has unsaved work, and otherwise
/// saves what it keeps and exits.
class QuitSequence {
  QuitSequence({
    required this.dialogs,
    required this._studio,
    required this._skinStudio,
    required this._save,
    required this._exit,
  });

  final DialogManager dialogs;
  final StudioController? Function() _studio;
  final SkinStudio? Function() _skinStudio;

  /// Saves the window layout, the playlist and the like, before the exit.
  final Future<void> Function() _save;

  /// Ends the process.
  final void Function() _exit;

  /// The studios whose unsaved changes were answered for the quit.
  final Set<AmpedDialog> _confirmed = {};

  /// Whether quitting must wait: a studio has unsaved changes, which it is
  /// then brought forward to ask about, quitting once that is answered.
  bool hold() {
    final vis = _studio();
    if (vis != null && vis.hasUnsaved) {
      if (_ask(AmpedDialog.visStudio, vis.confirmLeaving)) return true;
    }
    final skin = _skinStudio();
    if (skin != null && skin.hasUnsaved) {
      if (_ask(AmpedDialog.skinStudio, skin.confirmLeaving)) return true;
    }
    return false;
  }

  bool _ask(AmpedDialog studio, Future<bool> Function() confirmLeaving) {
    if (_confirmed.contains(studio)) return false;
    dialogs.open(studio);
    unawaited(() async {
      if (!await confirmLeaving()) return;
      _confirmed.add(studio);
      await quit();
    }());
    return true;
  }

  /// Saves what the app keeps, marks the log as that of a run that did not
  /// crash, and quits, unless it must [hold] first. A bug in the save leaves
  /// the log unmarked, and the app quits all the same.
  Future<void> quit() async {
    if (hold()) return;
    try {
      await _save();
      AppLogging.markClean();
    } on Object catch (error, stackTrace) {
      // The exit would end the app before anything else could log it.
      Arcane.log(
        "Quitting without everything saved",
        level: Level.error,
        module: "QuitSequence",
        method: "quit",
        stackTrace: stackTrace,
        metadata: {"error": "$error"},
      );
    } finally {
      _exit();
    }
  }
}

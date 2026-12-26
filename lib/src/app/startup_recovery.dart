import "package:amped_skins/amped_skins.dart";
import "package:amped_storage/amped_storage.dart";

import "../common/amped_dialog.dart";
import "../dialogs/startup_recovery_page.dart";
import "dialog_manager.dart";
import "startup_guard.dart";

/// What the app asks, and does about the answer, after a start that didn't
/// finish: the skin it was putting on is left off, and the user chooses to
/// keep what runs, to try the skin again, or to reset its settings first.
class StartupRecovery {
  StartupRecovery({
    required this.skins,
    required this.dialogs,
    required this.store,
    required this._guard,
    required this._saveActiveSkin,
    required this._reportLoadFailure,
  });

  final void Function(String name) _reportLoadFailure;

  final SkinManager skins;
  final DialogManager dialogs;
  final KeyValueStore store;
  final StartupGuard? Function() _guard;

  /// Remembers [name] as the skin to start with.
  final Future<void> Function(String name) _saveActiveSkin;

  /// Whether anything is saved for the skin a safe start left off.
  bool skippedSkinHasSettings = false;

  /// The skins other than [skin], whose settings a reset must leave alone.
  Iterable<String> _skinsBeside(String skin) => [
    for (final info in skins.skins)
      if (info.name != skin) info.name,
  ];

  /// Asks what to go on with after a safe start; nothing when no skin was
  /// left off.
  Future<void> offer() async {
    final skipped = skins.skippedSkin;
    if (skipped == null) return;
    skippedSkinHasSettings = SkinSettings.any(
      store,
      skipped.name,
      others: _skinsBeside(skipped.name),
    );
    dialogs.open(AmpedDialog.startupRecovery);
  }

  /// After a safe start: goes on as [choice] says.
  Future<void> answer(StartupRecoveryChoice choice) async {
    final skipped = skins.skippedSkin;
    dialogs.close(AmpedDialog.startupRecovery);
    if (skipped == null) return;
    skins.skippedSkin = null;
    if (choice == StartupRecoveryChoice.keep) {
      await _saveActiveSkin(skins.active.name);
      return;
    }
    if (choice == StartupRecoveryChoice.resetAndRetry) {
      await SkinSettings.reset(
        store,
        skipped.name,
        others: _skinsBeside(skipped.name),
      );
    }
    await _guard()?.begin();
    if (!await skins.apply(skipped)) _reportLoadFailure(skipped.name);
    _guard()?.settle();
  }
}

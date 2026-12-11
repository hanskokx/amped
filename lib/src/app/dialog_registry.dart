import "package:amped_l10n/amped_l10n.dart";
import "package:material_ui/material_ui.dart";

import "../common/amped_dialog.dart";
import "amped_shell.dart";

/// Builds the contents of a dialog window.
typedef DialogBody = Widget Function(AmpedShell shell, AmpedDialog dialog);

/// What a dialog needs beyond where its window goes: the title of its window
/// and the contents of it. The dialog manager and the window host know
/// dialogs only by this, so a dialog is added by registering it.
class DialogSpec {
  const DialogSpec({
    required this.title,
    required this.body,
    this.themed = true,
  });

  /// The window's title.
  final String Function(AppLocalizations text) title;

  /// The window's contents.
  final DialogBody body;

  /// Whether the contents sit in the app's themed `MaterialApp`. The video
  /// and the visualizer fill their windows and bring their own.
  final bool themed;
}

/// The dialogs the app can open, by what each one is.
class DialogRegistry {
  final Map<AmpedDialog, DialogSpec> _specs = {};

  /// Registers how [dialog] is shown. A dialog is registered once.
  void register(AmpedDialog dialog, DialogSpec spec) {
    assert(!_specs.containsKey(dialog), "$dialog is registered twice");
    _specs[dialog] = spec;
  }

  /// Whether [dialog] has been registered.
  bool has(AmpedDialog dialog) => _specs.containsKey(dialog);

  /// How [dialog] is shown.
  DialogSpec specOf(AmpedDialog dialog) =>
      _specs[dialog] ?? (throw StateError("$dialog is not registered"));

  /// The window title of [dialog].
  String titleOf(AmpedDialog dialog, AppLocalizations text) =>
      specOf(dialog).title(text);
}

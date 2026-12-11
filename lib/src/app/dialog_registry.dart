import "package:amped_l10n/amped_l10n.dart";
import "package:material_ui/material_ui.dart";

import "../common/amped_dialog.dart";
import "amped_shell.dart";

/// Builds the contents of a dialog window.
typedef DialogBody = Widget Function(AmpedShell shell, AmpedDialog dialog);

/// What a dialog is: the size of its window, the title of it and the contents. The dialog manager and the window host know
/// dialogs only by this, so a dialog is added by registering it.
class DialogSpec {
  const DialogSpec({
    required this.size,
    required this.title,
    required this.body,
    this.themed = true,
    this.skinned = false,
    this.resizable = true,
    this.minSize,
  });

  /// The size the window opens at; for a skinned one, in skin pixels.
  final Size size;

  /// Whether the dialog is drawn in the skin, frame and all, in a window with
  /// no frame of its own.
  final bool skinned;

  /// Whether the user can resize the window. One that can't always opens at
  /// [size].
  final bool resizable;

  /// The least size the user can resize the window to, for the dialogs whose
  /// layouts stop fitting below it; null where any size will do.
  final Size? minSize;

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

  /// Every dialog that has been registered.
  Iterable<AmpedDialog> get dialogs => _specs.keys;

  /// Whether [dialog] has been registered.
  bool has(AmpedDialog dialog) => _specs.containsKey(dialog);

  /// How [dialog] is shown.
  DialogSpec specOf(AmpedDialog dialog) =>
      _specs[dialog] ?? (throw StateError("$dialog is not registered"));

  /// The window title of [dialog].
  String titleOf(AmpedDialog dialog, AppLocalizations text) =>
      specOf(dialog).title(text);
}

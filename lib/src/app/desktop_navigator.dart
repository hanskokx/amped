import "package:amped_core/amped_core.dart";

import "../common/amped_dialog.dart";
import "dialog_manager.dart";

/// The desktop's [AppNavigator]: each destination is a dialog window.
class DesktopNavigator implements AppNavigator {
  DesktopNavigator(this._dialogs, {this.onOpen});

  final DialogManager _dialogs;

  /// Told before a destination opens, so the window it is in can show the page
  /// it is.
  final void Function(AppDestination destination)? onOpen;

  static AmpedDialog _dialogOf(AppDestination destination) =>
      switch (destination) {
        AppDestination.preferences ||
        AppDestination.skins ||
        AppDestination.mediaSources => AmpedDialog.preferences,
        AppDestination.about => AmpedDialog.about,
      };

  @override
  void open(AppDestination destination) {
    onOpen?.call(destination);
    _dialogs.open(_dialogOf(destination));
  }

  @override
  void close(AppDestination destination) =>
      _dialogs.close(_dialogOf(destination));

  @override
  bool isOpen(AppDestination destination) =>
      _dialogs.windows.containsKey(_dialogOf(destination));
}

import "package:amped_core/amped_core.dart";

import "../common/amped_dialog.dart";
import "dialog_manager.dart";

/// The desktop's [AppNavigator]: each destination is a dialog window.
class DesktopNavigator implements AppNavigator {
  DesktopNavigator(this._dialogs);

  final DialogManager _dialogs;

  static AmpedDialog _dialogOf(AppDestination destination) =>
      switch (destination) {
        AppDestination.preferences => AmpedDialog.preferences,
        AppDestination.about => AmpedDialog.about,
      };

  @override
  void open(AppDestination destination) =>
      _dialogs.open(_dialogOf(destination));

  @override
  void close(AppDestination destination) =>
      _dialogs.close(_dialogOf(destination));

  @override
  bool isOpen(AppDestination destination) =>
      _dialogs.windows.containsKey(_dialogOf(destination));
}

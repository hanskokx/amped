import "package:amped/src/app/dialog_registry.dart";
import "package:amped/src/common/amped_dialog.dart";
import "package:amped/src/dialogs/dialog_specs.dart";

/// How the app registers [dialog]: its size and how it behaves.
DialogSpec specOf(AmpedDialog dialog) {
  final registry = DialogRegistry();
  registerAmpedDialogs(registry);
  return registry.specOf(dialog);
}

/// Every dialog the app registers.
List<AmpedDialog> get registeredDialogs {
  final registry = DialogRegistry();
  registerAmpedDialogs(registry);
  return registry.dialogs.toList();
}

import "package:amped/src/common/amped_dialog.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";

import "registered_dialogs.dart";

void main() {
  test("Preferences can't be made smaller than its pages fit in", () {
    expect(specOf(AmpedDialog.preferences).resizable, isTrue);
    expect(specOf(AmpedDialog.preferences).minSize, const Size(860, 560));
    expect(
      specOf(AmpedDialog.preferences).size,
      specOf(AmpedDialog.preferences).minSize,
    );
  });
}

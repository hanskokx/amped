import "package:amped/src/common/amped_dialog.dart";
import "package:flutter/widgets.dart";
import "package:flutter_test/flutter_test.dart";

import "registered_dialogs.dart";

void main() {
  test("the update window has a fixed size", () {
    expect(specOf(AmpedDialog.update).resizable, isFalse);
    expect(specOf(AmpedDialog.update).size, const Size(620, 520));
  });
}

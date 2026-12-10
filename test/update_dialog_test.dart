import "package:amped/src/common/amped_dialog.dart";
import "package:flutter/widgets.dart";
import "package:flutter_test/flutter_test.dart";

void main() {
  test("the update window has a fixed size", () {
    expect(AmpedDialog.update.resizable, isFalse);
    expect(AmpedDialog.update.size, const Size(620, 520));
  });
}

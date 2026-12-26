import "dart:io";

import "package:flutter_test/flutter_test.dart";

// Nothing can start the whole app in a test, so this reads the order of the
// startup code: asking the injector for a service before it is registered
// stops the app before its first window.
void main() {
  for (final (file, register) in [
    ("lib/main.dart", "DesktopServices.register("),
    ("lib/src/mobile/mobile_app.dart", "MobileServices.register("),
  ]) {
    test("$file asks for the appearance only once it is registered", () {
      final source = File(file).readAsStringSync();
      final registered = source.indexOf(register);
      expect(registered, isNonNegative);
      expect(
        source.indexOf("injector<AppearanceService>()"),
        greaterThan(registered),
      );
    });
  }
}

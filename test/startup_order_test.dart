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
        source.indexOf("Injector.instance<AppearanceService>()"),
        greaterThan(registered),
      );
    });
  }

  for (final (file, before, open) in [
    // A second copy exits there, and must not touch the running one's log.
    ("lib/main.dart", "if (instance == null) exit(0);", "AppLogging.openFile("),
    (
      "lib/src/mobile/mobile_app.dart",
      "await AppLogging.init();",
      "MobileLogFile.open(",
    ),
  ]) {
    test("$file opens the log file in time to log a failed start", () {
      final source = File(file).readAsStringSync();
      final opened = source.indexOf(open);
      expect(source.indexOf(before), isNonNegative);
      expect(opened, greaterThan(source.indexOf(before)));
      expect(source.indexOf("await AppInjector.init("), greaterThan(opened));
    });
  }
}

import "dart:io";

import "package:flutter_test/flutter_test.dart";

void main() {
  test("iOS may look for both kinds of cast device", () {
    // Without these, iOS finds nothing and says nothing.
    final plist = File("ios/Runner/Info.plist").readAsStringSync();

    expect(plist, contains("<string>_googlecast._tcp</string>"));
    expect(plist, contains("<string>_fcast._tcp</string>"));
  });
}

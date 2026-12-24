import "dart:io";

import "package:amped/src/app/store_copy.dart";
import "package:flutter_test/flutter_test.dart";

void main() {
  group("on macOS", () {
    late Directory app;

    setUp(() => app = Directory.systemTemp.createTempSync("store_copy"));
    tearDown(() => app.deleteSync(recursive: true));

    bool copy() => isStoreCopy(
      system: "macos",
      executable: "${app.path}/Contents/MacOS/Amped",
    );

    test("a copy with a store receipt is from the App Store", () {
      File("${app.path}/Contents/_MASReceipt/receipt")
          .createSync(recursive: true);

      expect(copy(), isTrue);
    });

    test("a copy without one is not", () => expect(copy(), isFalse));
  });

  test("on Windows only a package the Microsoft Store signed counts", () {
    bool copy(int? origin) =>
        isStoreCopy(system: "windows", packageOrigin: () => origin);

    // Not a package at all: the installer's copy.
    expect(copy(null), isFalse);
    // Signed by a developer: a sideloaded MSIX.
    expect(copy(5), isFalse);
    expect(copy(3), isTrue);
  });

  test("Linux has no such store", () {
    expect(isStoreCopy(system: "linux"), isFalse);
  });
}

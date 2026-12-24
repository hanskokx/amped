import "dart:io";

import "package:flutter_test/flutter_test.dart";

/// Google Play restricts the permission to install packages, so only the
/// builds that don't go there may ask for it.
void main() {
  const permission = "android.permission.REQUEST_INSTALL_PACKAGES";
  String read(String path) => File(path).readAsStringSync();

  test("the main manifest, which the Play bundle is made from, asks not", () {
    expect(
      read("android/app/src/main/AndroidManifest.xml"),
      isNot(contains(permission)),
    );
  });

  test("the sideloaded release asks, and only when it isn't a bundle", () {
    expect(
      read("android/app/src/sideload/AndroidManifest.xml"),
      contains(permission),
    );
    expect(read("android/app/build.gradle.kts"), contains("if (!forPlay)"));
  });
}

import "dart:io";

import "package:amped_core/amped_core.dart";
import "package:flutter_test/flutter_test.dart";

void main() {
  test("current is the system the code runs on", () {
    expect(HostPlatform.current().name, Platform.operatingSystem);
  });

  test("only Android and iOS are mobile", () {
    expect(HostPlatform.values.where((p) => p.isMobile), [
      HostPlatform.android,
      HostPlatform.ios,
    ]);
  });
}

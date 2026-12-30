import "dart:io";

import "package:amped_core/amped_core.dart";
import "package:flutter_test/flutter_test.dart";

void main() {
  test("current is the system the code runs on", () {
    expect(HostPlatform.current().name, Platform.operatingSystem);
  });

  test("desktop and mobile split the five", () {
    expect(HostPlatform.values.where((p) => p.isDesktop), [
      HostPlatform.macos,
      HostPlatform.windows,
      HostPlatform.linux,
    ]);
    expect(
      HostPlatform.values.every((p) => p.isDesktop != p.isMobile),
      isTrue,
    );
  });
}

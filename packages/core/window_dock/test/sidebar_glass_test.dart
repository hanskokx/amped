import "package:flutter/foundation.dart";
import "package:flutter_test/flutter_test.dart";
import "package:window_dock/window_dock.dart";

void main() {
  bool has(TargetPlatform platform, [String version = ""]) =>
      hasSidebarGlass(platform: platform, windowsVersion: version);

  test("macOS always has glass behind a sidebar", () {
    expect(has(TargetPlatform.macOS), isTrue);
  });

  test("Windows has it from 11 22H2 on", () {
    String windows(int build) => '"Windows 10 Pro" 10.0 (Build $build)';
    expect(has(TargetPlatform.windows, windows(22621)), isTrue);
    expect(has(TargetPlatform.windows, windows(22000)), isFalse);
    expect(has(TargetPlatform.windows, "unknown"), isFalse);
  });

  test("Linux has none", () {
    expect(has(TargetPlatform.linux, "Linux (Build 30000)"), isFalse);
  });
}

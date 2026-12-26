import "dart:io";

import "package:amped_platform_ui/amped_platform_ui.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";

/// Names Material gives one icon twice, which the list holds under the other.
const _sameIcon = {"content_copy": "copy", "paste": "content_paste"};

void main() {
  // An icon with no drawing of a platform's own shows as Material's there, so
  // each one the app names has to be listed.
  test("every icon the app names has the platforms' own drawings", () {
    final named = RegExp(r"(?<!\w)Icons\.(\w+)");
    Set<String> iconsIn(File file) => {
      for (final match in named.allMatches(file.readAsStringSync()))
        _sameIcon[match[1]] ?? match[1]!,
    };
    final listed = iconsIn(File("lib/src/icons.dart"));
    final used = <String>{
      for (final folder in [
        Directory("../../../lib"),
        Directory("../../../packages/core"),
        Directory("../../../packages/feature"),
      ])
        for (final file in folder.listSync(recursive: true).whereType<File>())
          if (file.path.endsWith(".dart") &&
              file.path.contains("/lib/") &&
              !file.path.contains("amped_platform_ui"))
            ...iconsIn(file),
    };
    expect(used.difference(listed), isEmpty);
  });

  test("a listed icon is drawn the platform's way", () {
    expect(platformIconFor(Icons.undo, PlatformLook.material), Icons.undo);
    for (final look in [
      PlatformLook.drawnGlass,
      PlatformLook.fluent,
      PlatformLook.yaru,
    ]) {
      expect(platformIconFor(Icons.undo, look), isNot(Icons.undo));
    }
  });
}

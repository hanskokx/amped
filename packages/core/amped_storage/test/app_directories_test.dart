import "dart:io";

import "package:amped_storage/amped_storage.dart";
import "package:flutter_test/flutter_test.dart";
import "package:path_provider/path_provider.dart";

void main() {
  test("resolve gives both folders, and amped under support", () async {
    final result = await AppDirectories.resolve(
      support: () async => Directory("/s"),
      temporary: () async => Directory("/t"),
    );

    expect(result.value.support.path, "/s");
    expect(result.value.temporary.path, "/t");
    expect(result.value.amped.path, "/s${Platform.pathSeparator}amped");
  });

  test("a platform that cannot say is an error, not a throw", () async {
    final result = await AppDirectories.resolve(
      support: () async => throw MissingPlatformDirectoryException("none"),
    );

    expect(result.isFailure, isTrue);
  });
}

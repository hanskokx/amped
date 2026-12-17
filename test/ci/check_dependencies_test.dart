import "dart:io";

import "package:flutter_test/flutter_test.dart";

import "../../tool/ci/check_dependencies.dart";

/// A pubspec with [body], in a temp directory of its own.
File pubspecWith(String body) {
  final directory = Directory.systemTemp.createTempSync("pubspec_under_test");
  addTearDown(() => directory.deleteSync(recursive: true));
  return File("${directory.path}/pubspec.yaml")..writeAsStringSync(body);
}

void main() {
  group("localDependencies finds", () {
    test("a path dependency one level up", () {
      final deps = localDependencies(
        pubspecWith("""
dependencies:
  amped_core:
    path: ../amped_core
"""),
      );
      expect(deps, {"amped_core"});
    });

    test("a path dependency through the layer folders", () {
      // The shape every feature's pubspecs use: the dependency sits two
      // levels up, in another layer's folder.
      final deps = localDependencies(
        pubspecWith("""
dependencies:
  amped_core:
    path: ../../core/amped_core
  amped_l10n:
    path: ../../core/amped_l10n
  amped_playlist:
    path: ../../feature/amped_playlist
"""),
      );
      expect(deps, {"amped_core", "amped_l10n", "amped_playlist"});
    });

    test("a quoted path", () {
      final deps = localDependencies(
        pubspecWith("""
dependencies:
  amped_core:
    path: "../../core/amped_core"
"""),
      );
      expect(deps, {"amped_core"});
    });

    test("the names at the end of the path, however deep", () {
      final deps = localDependencies(
        pubspecWith("""
dependencies:
  amped_core:
    path: ../../../elsewhere/core/amped_core
"""),
      );
      expect(deps, {"amped_core"});
    });
  });

  group("localDependencies ignores", () {
    test("a dev dependency", () {
      final deps = localDependencies(
        pubspecWith("""
dependencies:
  crypto: ^3.0.6
dev_dependencies:
  amped_core:
    path: ../amped_core
"""),
      );
      expect(deps, isEmpty);
    });

    test("a hosted dependency and a path that is not relative", () {
      final deps = localDependencies(
        pubspecWith("""
dependencies:
  crypto: ^3.0.6
  path_provider: ^1.9.1
"""),
      );
      expect(deps, isEmpty);
    });

    test("a commented-out dependency", () {
      final deps = localDependencies(
        pubspecWith("""
dependencies:
  # amped_core:
  #   path: ../amped_core
"""),
      );
      expect(deps, isEmpty);
    });
  });

  test("reads the workspace's real pubspecs", () {
    // The regression this check guards: a path like ../../core/amped_core
    // used to match nothing, and the graph came out empty for every
    // package, so no edge was ever checked.
    final deps = localDependencies(
      File("packages/feature/amped_file_info/pubspec.yaml"),
    );
    expect(
      deps,
      containsAll(<String>{"amped_core", "amped_l10n", "amped_logging"}),
    );
  });
}

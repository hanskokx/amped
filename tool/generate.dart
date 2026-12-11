// Generates the code the packages need: the `*.mapper.dart` files of their
// Bloc events and states (dart_mappable).
//
// The generated files are not committed (`.gitignore` lists them), so this
// runs once after a checkout, after changing an event, a state or another
// `@MappableClass`, and in CI before anything is analyzed, tested or built.
//
// Run from the repository root: `dart run tool/generate.dart`. Pass package
// names to generate only for those (`dart run tool/generate.dart amped_skins`).

import "dart:io";

Future<void> main(List<String> arguments) async {
  final Directory packages = Directory("packages");
  if (!packages.existsSync()) {
    stderr.writeln("Run this from the repository root.");
    exit(2);
  }

  final List<Directory> generating = <Directory>[
    for (final FileSystemEntity entity in packages.listSync())
      if (entity is Directory &&
          (arguments.isEmpty || arguments.contains(_name(entity))) &&
          _usesBuildRunner(entity))
        entity,
  ]..sort((Directory a, Directory b) => a.path.compareTo(b.path));

  if (generating.isEmpty) {
    stderr.writeln("No package to generate for.");
    exit(2);
  }

  for (final Directory package in generating) {
    stdout.writeln("::group::${_name(package)}");
    final bool done =
        await _run(package, "flutter", <String>["pub", "get"]) &&
        await _run(package, "dart", <String>[
          "run",
          "build_runner",
          "build",
          "--delete-conflicting-outputs",
        ]);
    stdout.writeln("::endgroup::");
    if (!done) {
      stderr.writeln("Generating failed in ${package.path}.");
      exit(1);
    }
  }
  stdout.writeln("Generated code for ${generating.length} package(s).");
}

Future<bool> _run(
  Directory package,
  String executable,
  List<String> arguments,
) async {
  final ProcessResult result = await Process.run(
    executable,
    arguments,
    workingDirectory: package.path,
  );
  if (result.exitCode != 0) {
    stdout
      ..write(result.stdout)
      ..write(result.stderr);
  }
  return result.exitCode == 0;
}

String _name(Directory package) => package.uri.pathSegments.lastWhere(
  (String segment) => segment.isNotEmpty,
);

bool _usesBuildRunner(Directory package) {
  final File pubspec = File("${package.path}/pubspec.yaml");
  return pubspec.existsSync() &&
      RegExp(
        r"^\s+build_runner:",
        multiLine: true,
      ).hasMatch(pubspec.readAsStringSync());
}

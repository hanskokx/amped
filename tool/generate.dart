// Generates the code the packages need: the `*.mapper.dart` files of their
// Bloc events and states (dart_mappable).
//
// The generated files are not committed (`.gitignore` lists them), so this
// runs once after a checkout, after changing an event, a state or another
// `@MappableClass`, and in CI before anything is analyzed, tested or built.
//
// Run from the repository root: `dart run tool/generate.dart`. Pass package
// names to generate only for those (`dart run tool/generate.dart amped_skins`).
//
// With `--if-needed` a package whose generated files are all there, and newer
// than the sources they come from, is left alone. The editor's launch
// configurations run it that way before every launch.

import "dart:async";
import "dart:io";

const String _reset = "\x1B[0m";
const String _cyan = "\x1B[36m";
const String _green = "\x1B[32m";
const String _red = "\x1B[31m";
const String _dim = "\x1B[2m";
const List<String> _spinnerFrames = <String>[
  "▱▱▱",
  "▰▱▱",
  "▰▰▱",
  "▰▰▰",
  "▱▰▰",
  "▱▱▰",
  "▱▱▱",
];

Future<void> main(List<String> allArguments) async {
  final bool ifNeeded = allArguments.contains("--if-needed");
  final List<String> arguments = <String>[
    for (final String argument in allArguments)
      if (argument != "--if-needed") argument,
  ];
  final Directory packages = Directory("packages");
  if (!packages.existsSync()) {
    stderr.writeln("⚠️ Run this from the repository root.");
    exit(2);
  }

  final List<Directory> generating = <Directory>[
    for (final FileSystemEntity entity in packages.listSync())
      if (entity is Directory &&
          (arguments.isEmpty || arguments.contains(_name(entity))) &&
          _usesBuildRunner(entity) &&
          (!ifNeeded || _isStale(entity)))
        entity,
  ]..sort((Directory a, Directory b) => a.path.compareTo(b.path));

  if (generating.isEmpty) {
    if (ifNeeded) {
      stdout.writeln("✅ The generated code is up to date.");
      return;
    }
    stderr.writeln("✅ No package to generate for.");
    exit(2);
  }

  final bool isTty = stdout.hasTerminal;
  int completed = 0;

  for (final Directory package in generating) {
    final String pkgName = _name(package);
    final int index = completed + 1;
    String stage = "pub get";
    int tick = 0;

    void renderFrame() {
      if (!isTty) return;
      final String frame = _spinnerFrames[tick++ % _spinnerFrames.length];
      stdout.write(
        "\r\x1B[2K$_cyan$frame$_reset "
        "[$index/${generating.length}] "
        "Generating $pkgName $_dim($stage...)$_reset",
      );
    }

    if (!isTty) {
      stdout.writeln("▸ [$index/${generating.length}] Generating $pkgName...");
    } else {
      renderFrame();
    }

    final Timer? timer = isTty
        ? Timer.periodic(const Duration(milliseconds: 90), (_) => renderFrame())
        : null;

    bool done = false;
    try {
      final bool pubOk = await _run(package, "flutter", <String>["pub", "get"]);
      if (pubOk) {
        stage = "build_runner";
        renderFrame();
        done = await _run(package, "dart", <String>[
          "run",
          "build_runner",
          "build",
          "--delete-conflicting-outputs",
        ]);
      }
    } finally {
      timer?.cancel();
    }

    if (isTty) {
      stdout.write("\r\x1B[2K");
    }

    if (done) {
      _markGenerated(package);
      completed++;
      stdout.writeln(
        "$_green✔$_reset [$index/${generating.length}] Generated $pkgName",
      );
    } else {
      stdout.writeln(
        "$_red✖$_reset [$index/${generating.length}] Failed $pkgName",
      );
      stderr.writeln("Generating failed in ${package.path}.");
      exit(1);
    }
  }

  stdout.writeln(
    "\n$_green✨ Done!$_reset Generated code for $completed/${generating.length} package(s).",
  );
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
    // On Windows `flutter` is a batch file, which only a shell finds.
    runInShell: Platform.isWindows,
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

/// Whether the package's generated files are missing or older than a source.
bool _isStale(Directory package) {
  final Directory lib = Directory("${package.path}/lib");
  if (!lib.existsSync()) return false;
  DateTime? oldestGenerated;
  DateTime? newestSource;
  for (final FileSystemEntity entity in lib.listSync(recursive: true)) {
    if (entity is! File || !entity.path.endsWith(".dart")) continue;
    final DateTime modified = entity.lastModifiedSync();
    if (entity.path.endsWith(".mapper.dart")) {
      if (oldestGenerated == null || modified.isBefore(oldestGenerated)) {
        oldestGenerated = modified;
      }
      continue;
    }
    if (newestSource == null || modified.isAfter(newestSource)) {
      newestSource = modified;
    }
    // A source that names a generated part which is not there.
    final Match? part = RegExp(
      r"""part\s+["'](.+\.mapper\.dart)["']""",
    ).firstMatch(entity.readAsStringSync());
    if (part != null &&
        !File("${entity.parent.path}/${part.group(1)}").existsSync()) {
      return true;
    }
  }
  if (oldestGenerated == null) return true;
  return newestSource != null && newestSource.isAfter(oldestGenerated);
}

/// build_runner leaves an output alone when it would be the same, so its time
/// stays older than the sources it was checked against. Bringing it up to date
/// is what lets `--if-needed` tell a package that is done from one that is not.
void _markGenerated(Directory package) {
  final DateTime now = DateTime.now();
  for (final FileSystemEntity entity in Directory(
    "${package.path}/lib",
  ).listSync(recursive: true)) {
    if (entity is File && entity.path.endsWith(".mapper.dart")) {
      entity.setLastModifiedSync(now);
    }
  }
}

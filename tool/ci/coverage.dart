// Measures test coverage across the app and every package, and enforces a floor.
//
//   dart run tool/ci/coverage.dart                 run all tests, print the total
//   dart run tool/ci/coverage.dart --check         ...and fail below the floor
//   dart run tool/ci/coverage.dart --no-test --report 30
//                                               reuse lcov files, list the 30
//                                               files with the most uncovered lines
//
// The floor lives in tool/ci/coverage_threshold.txt (a percentage). CI runs
// `--check`, so a pull request that drops coverage below it fails.
//
// Each package is measured from its own tests, then the results are merged:
// a line counts as covered if any run hit it. Generated code and files listed
// in tool/ci/coverage_ignore.txt (one path prefix or `*suffix` per line) are left
// out.
import "dart:io";

Future<void> main(List<String> args) async {
  final check = args.contains("--check");
  final runTests = !args.contains("--no-test");
  final reportAt = args.indexOf("--report");
  final reportCount = reportAt >= 0 ? int.parse(args[reportAt + 1]) : 0;

  final root = Directory.current;
  final targets = <Directory>[Directory(".")];
  final packages = Directory("packages");
  if (packages.existsSync()) {
    // Packages live one level down, in their layer folder.
    final dirs = <Directory>[];
    for (final layer in packages.listSync().whereType<Directory>()) {
      dirs.addAll(layer.listSync().whereType<Directory>());
    }
    dirs.sort((a, b) => a.path.compareTo(b.path));
    targets.addAll(dirs.where((d) => Directory("${d.path}/test").existsSync()));
  }

  // path -> line number -> hits
  final lines = <String, Map<int, int>>{};

  for (final dir in targets) {
    final prefix = dir.path == "." ? "" : "${dir.path}/";
    final lcov = File("${dir.path}/coverage/lcov.info");
    if (runTests) {
      stdout.writeln('== testing ${prefix.isEmpty ? 'app' : prefix}');
      final result = await Process.start(
        "flutter",
        ["test", "--coverage"],
        workingDirectory: dir.path,
        mode: ProcessStartMode.inheritStdio,
      );
      if (await result.exitCode != 0) {
        stderr.writeln("Tests failed in ${dir.path}");
        exit(1);
      }
    }
    if (!lcov.existsSync()) continue;
    String? file;
    for (final line in lcov.readAsLinesSync()) {
      if (line.startsWith("SF:")) {
        var path = line.substring(3);
        // Files outside the folder under test (other packages) are reported
        // relative to it, so make everything relative to the repository.
        if (!path.startsWith("packages/") && !path.startsWith("lib/")) {
          path = _normalize("${dir.path}/$path", root);
        } else if (prefix.isNotEmpty && path.startsWith("lib/")) {
          path = "$prefix$path";
        }
        file = path;
        lines.putIfAbsent(file, () => {});
      } else if (line.startsWith("DA:") && file != null) {
        final parts = line.substring(3).split(",");
        final n = int.parse(parts[0]);
        final hits = int.parse(parts[1]);
        final map = lines[file]!;
        map[n] = (map[n] ?? 0) > hits ? map[n]! : hits;
      }
    }
  }

  // Files no test loads are absent from lcov, so count their code as missed.
  // Executable lines are estimated: not blank, a comment, or a directive.
  final libs = <Directory>[
    Directory("lib"),
    ...targets.skip(1).map((d) => Directory("${d.path}/lib")),
  ];
  for (final lib in libs.where((d) => d.existsSync())) {
    for (final f in lib.listSync(recursive: true).whereType<File>()) {
      if (!f.path.endsWith(".dart")) continue;
      final path = f.path.startsWith("./") ? f.path.substring(2) : f.path;
      if (lines.containsKey(path)) continue;
      final map = <int, int>{};
      final src = f.readAsLinesSync();
      for (var i = 0; i < src.length; i++) {
        final t = src[i].trim();
        if (t.isEmpty ||
            t.startsWith("//") ||
            t.startsWith("import ") ||
            t.startsWith("export ") ||
            t.startsWith("part ") ||
            t.startsWith("library") ||
            t == "}" ||
            t == "});" ||
            t == ");") {
          continue;
        }
        map[i + 1] = 0;
      }
      lines[path] = map;
    }
  }

  final ignore = _readList("tool/ci/coverage_ignore.txt");
  bool ignored(String path) {
    if (path.endsWith(".g.dart") ||
        path.endsWith(".mapper.dart") ||
        path.endsWith(".freezed.dart") ||
        path.contains("/generated/")) {
      return true;
    }
    for (final rule in ignore) {
      if (rule.startsWith("*")
          ? path.endsWith(rule.substring(1))
          : path.startsWith(rule)) {
        return true;
      }
    }
    return false;
  }

  var total = 0;
  var covered = 0;
  final missed = <String, int>{};
  final all = <String, int>{};
  lines.forEach((path, map) {
    if (ignored(path)) return;
    final c = map.values.where((h) => h > 0).length;
    total += map.length;
    covered += c;
    missed[path] = map.length - c;
    all[path] = map.length;
  });

  final percent = total == 0 ? 0.0 : 100 * covered / total;
  stdout.writeln(
    "Coverage: ${percent.toStringAsFixed(2)}% ($covered of $total lines)",
  );

  if (reportCount > 0) {
    final worst = missed.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    for (final e in worst.take(reportCount)) {
      stdout.writeln(
        "${e.value.toString().padLeft(6)} / ${all[e.key]}  ${e.key}",
      );
    }
  }

  if (check) {
    final floor = double.parse(
      File("tool/ci/coverage_threshold.txt").readAsStringSync().trim(),
    );
    if (percent + 1e-9 < floor) {
      stderr.writeln(
        "Coverage ${percent.toStringAsFixed(2)}% is below the required $floor%. "
        "Add tests for the code you changed.",
      );
      exit(1);
    }
    stdout.writeln("Coverage meets the required $floor%.");
  }
}

List<String> _readList(String path) {
  final f = File(path);
  if (!f.existsSync()) return const [];
  return f
      .readAsLinesSync()
      .map((l) => l.trim())
      .where((l) => l.isNotEmpty && !l.startsWith("#"))
      .toList();
}

String _normalize(String path, Directory root) {
  final parts = <String>[];
  for (final p in path.split("/")) {
    if (p == "..") {
      if (parts.isNotEmpty) parts.removeLast();
    } else if (p != "." && p.isNotEmpty) {
      parts.add(p);
    }
  }
  final joined = '/${parts.join('/')}';
  return joined.startsWith("${root.path}/")
      ? joined.substring(root.path.length + 1)
      : joined;
}

// Fails when converted code breaks one of the code rules.
//
// Run from the repository root, after `flutter pub get` (it resolves the
// workspace with the analyzer package, so it needs the package config), and
// build_runner (code that names a missing file can't be judged, so once
// anything is converted, one anywhere in the workspace fails the check):
//
//     dart run tool/ci/check_code_rules.dart
//
// The rules are in docs/architecture.md ("Code rules") and
// docs/errors-and-logging.md ("Results", "Logging"). Reported, in the files
// under [converted]:
//
// * `file-length`: a file over [maxLines] lines.
// * `constant-message`: a log message that is not a constant, `Arcane.log`
//   passed on as a value, and any use of `debugPrint`. A choice between two
//   constants is two messages, so two calls. The text of `developer.log` and
//   the label of `debugPrintStack` are messages too.
// * `log-in-build`: a log in a widget's `build` or a painter's `paint`, or in a
//   closure inside one. A closure given to an argument named `on...` is an
//   event's and may log, but not in a builder inside it.
// * `top-level`: a variable or function outside a class, other than `main`.
// * `missing-doc`: a type, private ones included, or a public member of a
//   public type with no `///` comment, or of a private one that a public type
//   inherits from. An override inherits its comment, and a setter shares its
//   getter's.
// * `side-effect`: looking up what should be passed in, outside
//   [compositionRoots] and `main`: a platform folder, the injector, a
//   singleton (a static `I`, `shared` or `instance`; Flutter's bindings may be
//   used), the system or the environment (`Platform`, but not its separators,
//   and `defaultTargetPlatform`), the app's version, the device, the stored
//   settings, the clock, or a random source without a seed. The packages
//   that own a platform may ask which it is.
// * `throw`: a throw of anything but an `Error`, or an exception given to
//   `Future.error` or `completeError`.
// * `catch`: a `catch` whose innermost function does not return a `Result`, or
//   a `catchError`, `then(onError:)` or `handleError` that does not make one
//   either. A `listen(onError:)` is let through.
// * `discarded-result`: a `Result`, or a future or list of them, that nothing
//   takes. That includes `unawaited`, a function returning `void` whose `=>`
//   gives one, one given as a callback that returns `void`, one named `_`, and
//   a `then` whose callback does not read it.
// * `log-name`: a control with a handler and no `logName`, a menu shown without
//   one, a name that is neither a constant nor passed on from a `logName`, and
//   Flutter's `RadioGroup`, which takes none. Not in amped_platform_ui, whose
//   controls are built from each other.
// * `unused-declaration`, `unused-file` and `unused-dependency`: what neither
//   the app, the website nor a tool uses. See unused_code.dart.
//
// A helper that takes a message and passes it on marks the parameter
// `@mustBeConst` (`package:meta`, also in Flutter's foundation library).
// Without the mark, passing the parameter to `Arcane.log` is a finding. With
// it, the helper's callers are held to the same rule as those of `Arcane.log`:
// here in converted code, and by `flutter analyze` everywhere.
//
// A converted package's `bin/` and `hook/` are checked with its `lib/`.
//
// Not checked: generated files. A line with `// code-rules: allowed (<reason>)`
// above it is let through; above a declaration, the comment may also go over
// its documentation and annotations. For the length of a file, or one that
// nothing imports, it is the file's first line, and for a dependency a `#`
// comment in the pubspec. The reason is required.
import "dart:io";

import "package:analyzer/dart/analysis/analysis_context_collection.dart";
import "package:analyzer/dart/analysis/results.dart";

import "check_localizations.dart"
    show includedPaths, packageDirs, productionFiles;
import "code_rules/declaration_rules.dart";
import "code_rules/log_name_rule.dart";
import "code_rules/logging_rules.dart";
import "code_rules/result_rules.dart";
import "code_rules/rule.dart";
import "code_rules/side_effect_rule.dart";
import "code_rules/unresolved_code.dart";
import "unused_code.dart";

export "code_rules/rule.dart" show Finding;

/// The folders and files that follow the rules, relative to the root. The list
/// only grows. An entry that matches no file fails the check.
const Set<String> converted = <String>{
  "lib/src/app/playlist_persistence.dart",
  "lib/src/app/playlist_recovery.dart",
  "lib/src/app/unreadable_list.dart",
  "lib/src/dialogs/recover_playlist_page.dart",
  "lib/src/player/crossfade_rule.dart",
  "lib/src/player/eqf.dart",
  "lib/src/player/equalizer.dart",
  "lib/src/player/equalizer_control.dart",
  "lib/src/player/loading_notice.dart",
  "lib/src/player/opened_track.dart",
  "lib/src/player/play_order.dart",
  "lib/src/player/play_requests.dart",
  "lib/src/player/playback_clock.dart",
  "lib/src/player/playback_options.dart",
  "lib/src/player/playback_outputs.dart",
  "lib/src/player/playback_transport.dart",
  "lib/src/player/player_assembly.dart",
  "lib/src/player/player_delegates.dart",
  "lib/src/player/player_layout_delegate.dart",
  "lib/src/player/player_parts.dart",
  "lib/src/player/player_state.dart",
  "lib/src/player/player_tag_cache.dart",
  "lib/src/player/player_vis_source.dart",
  "lib/src/player/progress_tracker.dart",
  "lib/src/player/setting_saver.dart",
  "lib/src/player/subtitle_files.dart",
  "lib/src/player/subtitle_loader.dart",
  "lib/src/player/track_opener.dart",
  "lib/src/player/track_starter.dart",
  "lib/src/player/track_titles.dart",
  "lib/src/player/unplayable_tracks.dart",
  "lib/src/player/volume_control.dart",
  "lib/src/player/window_layout.dart",
  "lib/src/player/window_layout_state.dart",
  "lib/src/player/window_layout_store.dart",
  "packages/core/amped_core",
  "packages/core/amped_device",
  "packages/core/amped_fallback_fonts",
  "packages/core/amped_l10n",
  "packages/core/amped_logging",
  "packages/core/amped_storage",
  "packages/core/amped_vis_api",
  "packages/feature/amped_playlist/lib/src/classes/playlist_file.dart",
};

/// The files whose code may look things up and hand them down: the entry
/// points and what registers the services, and the two files of amped_storage
/// that own a lookup.
const Set<String> compositionRoots = <String>{
  "lib/main.dart",
  "lib/src/app/app_injector.dart",
  "lib/src/app/desktop_services.dart",
  "lib/src/mobile/background_refresh.dart",
  "lib/src/mobile/mobile_app.dart",
  "lib/src/mobile/mobile_services.dart",
  "lib/src/player/player_assembly.dart",
  "packages/core/amped_logging/lib/src/app_logging.dart",
  "packages/core/amped_storage/lib/src/app_directories.dart",
  "packages/core/amped_storage/lib/src/key_value_store.dart",
};

/// What to do about a finding of each rule.
const Map<String, String> remedies = <String, String>{
  "file-length":
      "Give each job in the file a class, in a file of its own. A table of "
      "data has the allowance on its first line.",
  "constant-message":
      "Log a constant with Arcane.log, and put what varies in metadata. A "
      "helper marks the message it passes on @mustBeConst.",
  "log-in-build": "Log where the change is made, not where it is drawn.",
  "top-level": "Move it into the class whose job it is.",
  "missing-doc": "Say in a /// comment what it does and what callers need.",
  "side-effect":
      "Take it as a constructor parameter, and look it up in a composition "
      "root. Pass a value that changes as a function.",
  "throw": "Return a Result with the error. Throw only for a bug.",
  "catch":
      "Catch with Guard (amped_core), or in a function that returns a Result.",
  "discarded-result": "Handle both cases, with fold or match.",
  "log-name":
      "Give it a logName, a fixed name such as playlist.save. A RadioGroup is "
      "a PlatformRadioGroup, which takes one.",
  "unused-declaration":
      "Delete it, and the tests that are its only users. If a test reaches "
      "code in use through it, mark it @visibleForTesting.",
  "unused-file": "Delete it, and the tests that are its only users.",
  "unused-dependency":
      "Take it out of the pubspec, or move it to dev_dependencies if only "
      "tests use it. A font or a native library that nothing imports has the "
      "allowance above it, after a #.",
};

/// The rules that [unit], at [path], breaks, in the order of the file.
List<Finding> check(String path, ResolvedUnitResult unit) {
  final rules = <Rule>[
    DeclarationRules(path, unit),
    LoggingRules(path, unit),
    // Resolving what the rest is made with is what a composition root is for.
    if (!compositionRoots.contains(path)) SideEffectRule(path, unit),
    ResultRules(path, unit),
    if (!path.startsWith("$controlsPackage/")) LogNameRule(path, unit),
  ];
  for (final rule in rules) {
    unit.unit.accept(rule);
  }
  return [for (final rule in rules) ...rule.found]
    ..sort((a, b) => a.line.compareTo(b.line));
}

/// The hand-written files of the app and the packages under [root]: what is in
/// `lib/`, and the commands and build hooks beside it.
Iterable<File> _sourceFiles(Directory root) => [
  ...productionFiles(root),
  for (final package in [root, ...packageDirs(root)])
    for (final folder in const ["bin", "hook"])
      if (Directory("${package.path}/$folder") case final found
          when found.existsSync())
        ...found
            .listSync(recursive: true)
            .whereType<File>()
            .where(
              (file) =>
                  file.path.endsWith(".dart") &&
                  !file.path.endsWith(".g.dart") &&
                  !file.path.endsWith(".mapper.dart"),
            ),
]..sort((a, b) => a.path.compareTo(b.path));

/// The files under [root] that an entry of [converted] names, by their path
/// relative to it.
Map<String, File> convertedFiles(Directory root, Set<String> converted) {
  final files = <String, File>{};
  for (final file in _sourceFiles(root)) {
    final path = file.path
        .substring(root.path.length + 1)
        .replaceAll(Platform.pathSeparator, "/");
    if (converted.any((entry) => isUnder(entry, path))) files[path] = file;
  }
  return files;
}

/// The entries of [converted] that name none of the files at [paths].
List<String> staleEntries(Iterable<String> paths, Set<String> converted) => [
  for (final entry in converted)
    if (!paths.any((path) => isUnder(entry, path))) entry,
];

Future<void> main() async {
  final root = Directory.current;
  final files = convertedFiles(root, converted);

  final stale = staleEntries(files.keys, converted);
  if (stale.isNotEmpty) {
    stderr.writeln("Entries of `converted` that match no file:");
    for (final entry in stale) {
      stderr.writeln("  - $entry");
    }
    exit(1);
  }

  final findings = <Finding>[];
  if (files.isNotEmpty) {
    final collection = AnalysisContextCollection(
      includedPaths: includedPaths(root),
    );
    try {
      for (final MapEntry(key: path, value: file) in files.entries) {
        final result = await collection
            .contextFor(file.path)
            .currentSession
            .getResolvedUnit(file.path);
        if (result is! ResolvedUnitResult) {
          stderr.writeln("Could not analyze $path.");
          exit(2);
        }
        findings.addAll(check(path, result));
      }
    } finally {
      await collection.dispose();
    }
    try {
      findings.addAll(
        await const UnusedCode().check(root, converted: converted),
      );
    } on UnresolvedCode catch (error) {
      stderr.writeln(error);
      exit(2);
    }
  }

  if (findings.isNotEmpty) {
    stderr.writeln("${findings.length} places break the code rules:");
    for (final finding in findings) {
      stderr.writeln("  - $finding");
    }
    stderr.writeln();
    for (final rule in {for (final finding in findings) finding.rule}) {
      stderr.writeln("$rule: ${remedies[rule]}");
    }
    stderr
      ..writeln()
      ..writeln(
        "Where a rule really can't hold, put "
        "`// code-rules: allowed (<reason>)` on the line above.",
      );
    exit(1);
  }

  stdout.writeln(
    "Converted code follows the code rules (${files.length} files).",
  );
}

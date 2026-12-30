// Finds code in the converted packages that nothing uses, for
// check_code_rules.dart:
//
// * `unused-declaration`: a declaration that nothing which runs refers to. A
//   test does not count, unless what it reaches is marked `@visibleForTesting`.
//   Nor does an export, a comment or the declaration itself. An override is
//   judged with what it overrides, which is where it is reported.
// * `unused-file`: a file that nothing imports, exports or has as a part.
// * `unused-dependency`: a dependency that nothing imports. One that only the
//   tests import is a dev dependency.
//
// All the hand-written and generated code of the workspace is read, with its
// tools and the website, since a use can be anywhere. Converted code counts as
// a user only if it is used itself; all other code counts. So a file whose
// imports or parts are missing stops the check: what it uses would look unused.
//
// The website has its own dependencies, which are not fetched for this check.
// What it calls on a value of an unknown type counts as a use of every member
// of that name, as does a call on a `dynamic` value.
import "dart:io";

import "package:analyzer/dart/analysis/analysis_context_collection.dart";
import "package:analyzer/dart/analysis/results.dart";
import "package:analyzer/dart/ast/ast.dart";
import "package:analyzer/dart/element/element.dart";

import "code_rules/rule.dart";
import "code_rules/unresolved_code.dart";
import "code_rules/unused_dependencies.dart";
import "code_rules/usage.dart";
import "code_rules/usage_collector.dart";

/// Finds the declarations, files and dependencies that nothing uses.
class UnusedCode {
  const UnusedCode({this.sdkPath});

  /// Where the Dart SDK is, when it is not the one that is running.
  final String? sdkPath;

  /// The folders of a package whose code is a test.
  static const Set<String> _testFolders = {
    "integration_test",
    "test",
    "test_driver",
  };

  /// The folders of a package with no Dart of ours: what is built, and the
  /// platforms' own. Deeper down, `windows` is a name like any other.
  static const Set<String> _skippedFolders = {
    "android",
    "build",
    "coverage",
    "ios",
    "linux",
    "macos",
    "windows",
  };

  static final RegExp _generated = RegExp(
    r"\.(g|mapper|freezed)\.dart$|/(generated|l10n)/",
  );
  static final RegExp _builderImport = RegExp(
    r"""^\s+import:\s*["']?package:(\w+)/([^"'\s]+)""",
    multiLine: true,
  );
  static final RegExp _builderNames = RegExp(
    r"^\s+builder_factories:\s*((?:\[[^\]]*\])|(?:\s*-.*\n?)+)",
    multiLine: true,
  );

  static final RegExp _lastSeparator = RegExp(r"[/\\]$");

  static String _nameOf(FileSystemEntity entity) =>
      entity.path.split(Platform.pathSeparator).last;

  /// The files under [folder] that are ours.
  static Iterable<File> _filesIn(Directory folder) sync* {
    final entities = folder.listSync(followLinks: false);
    final isPackage = entities.any((each) => _nameOf(each) == "pubspec.yaml");
    for (final entity in entities) {
      final name = _nameOf(entity);
      if (entity is File) yield entity;
      if (entity is Directory &&
          !name.startsWith(".") &&
          !(isPackage && _skippedFolders.contains(name))) {
        yield* _filesIn(entity);
      }
    }
  }

  /// What nothing uses among the files under [root] that [converted] names.
  ///
  /// Throws an [UnresolvedCode] when a file of the workspace names one that is
  /// missing, as generated ones are before build_runner has run.
  Future<List<Finding>> check(
    Directory root, {
    required Set<String> converted,
  }) async {
    if (converted.isEmpty) return const <Finding>[];
    String relative(String path) => path
        .substring(root.path.length + 1)
        .replaceAll(Platform.pathSeparator, "/");
    bool isConverted(String path) =>
        converted.any((entry) => isUnder(entry, path));

    final files = _filesIn(root).toList()
      ..sort((a, b) => a.path.compareTo(b.path));
    final pubspecs = files
        .where((file) => _nameOf(file) == "pubspec.yaml")
        .toList();
    bool isTest(File file) {
      final package = _ownerOf(file, pubspecs)?.parent ?? root;
      final inPackage = file.path.substring(package.path.length + 1);
      return _testFolders.contains(
        inPackage.split(Platform.pathSeparator).first,
      );
    }

    final dart = files.where((file) => file.path.endsWith(".dart"));
    final code = dart.where((file) => !isTest(file)).toList();
    final paths = {for (final file in code) file.path};

    final usage = Usage();
    final usedFiles = <String>{};
    final dependencies = UnusedDependencies(root);
    final fetched = {
      for (final package in dependencies.packages().values)
        Directory.fromUri(package).absolute.path
            .replaceFirst(_lastSeparator, ""),
    };
    final missing = <String>[];
    final judged = <String>[];
    // Named one by one, the files share an analysis context, and the SDK and
    // Flutter are read once rather than for each package.
    final collection = AnalysisContextCollection(
      includedPaths: paths.toList(),
      sdkPath: sdkPath,
    );
    try {
      for (final path in paths) {
        final unit = await collection
            .contextFor(path)
            .currentSession
            .getResolvedUnit(path);
        if (unit is! ResolvedUnitResult) {
          throw StateError("Could not analyze ${relative(path)}.");
        }
        final file = relative(path);
        final owner = _ownerOf(File(path), pubspecs);
        if (owner == null || fetched.contains(owner.parent.path)) {
          missing.addAll(UnresolvedCode.placesIn(file, unit));
        }
        final isGenerated = _generated.hasMatch(file);
        unit.unit.accept(
          UsageCollector(
            usage,
            unit,
            path: file,
            converted: isConverted(file),
            generated: isGenerated,
            inWorkspace: paths.contains,
          ),
        );
        _readDirectives(unit.unit, usage, usedFiles);
        if (isConverted(file) && !isGenerated && !_isAllowedFile(unit)) {
          judged.add(path);
        }
        if (unit.unit.declarations.any(
          (each) => each is FunctionDeclaration && each.name.lexeme == "main",
        )) {
          usedFiles.add(path);
        }
      }
    } finally {
      await collection.dispose();
    }

    if (missing.isNotEmpty) throw UnresolvedCode(missing);

    _readBuilders(files, pubspecs, usage, usedFiles);

    final unusedFiles = [
      for (final path in judged)
        if (!usedFiles.contains(path)) relative(path),
    ];
    return [
      for (final path in unusedFiles) Finding(path, 1, "unused-file"),
      for (final finding in usage.settle())
        // The file says it for all that is in it.
        if (!unusedFiles.contains(finding.path)) finding,
      for (final pubspec in pubspecs)
        if (_isConvertedPubspec(relative(pubspec.path), converted))
          ...dependencies.check(
            relative(pubspec.path),
            pubspec,
            code: code.where((file) => _ownerOf(file, pubspecs) == pubspec),
            tests: dart.where(
              (file) => isTest(file) && _ownerOf(file, pubspecs) == pubspec,
            ),
          ),
    ]..sort((a, b) {
      final byPath = a.path.compareTo(b.path);
      return byPath != 0 ? byPath : a.line.compareTo(b.line);
    });
  }

  /// The app's own code is `lib`, and its pubspec is beside it.
  static bool _isConvertedPubspec(String path, Set<String> converted) =>
      converted.any((entry) => isUnder(entry, path)) ||
      path == "pubspec.yaml" && converted.contains("lib");

  /// The pubspec, of [pubspecs], of the package that [file] is in.
  static File? _ownerOf(File file, List<File> pubspecs) {
    File? owner;
    for (final pubspec in pubspecs) {
      final folder = pubspec.parent.path;
      if (file.path.startsWith("$folder${Platform.pathSeparator}") &&
          folder.length > (owner?.parent.path.length ?? 0)) {
        owner = pubspec;
      }
    }
    return owner;
  }

  static bool _isAllowedFile(ResolvedUnitResult unit) =>
      allowance.hasMatch(unit.content.split("\n").first.trim());

  /// Notes in [usedFiles] the files that [unit] imports, exports and is made
  /// of, and in [usage] those that stand in for each other.
  static void _readDirectives(
    CompilationUnit unit,
    Usage usage,
    Set<String> usedFiles,
  ) {
    for (final directive in unit.directives) {
      final named = <DirectiveUri?>[
        if (directive is ImportDirective) directive.libraryImport?.uri,
        if (directive is ExportDirective) directive.libraryExport?.uri,
        if (directive is PartDirective) directive.partInclude?.uri,
        if (directive is NamespaceDirective)
          for (final each in directive.configurations) each.resolvedUri,
      ];
      final paths = {
        for (final uri in named)
          if (uri is DirectiveUriWithSource) uri.source.fullName,
      };
      usedFiles.addAll(paths);
      if (named.length > 1) usage.addAlternatives(paths);
    }
  }

  /// Notes the builders that each `build.yaml` has build_runner call.
  static void _readBuilders(
    List<File> files,
    List<File> pubspecs,
    Usage usage,
    Set<String> usedFiles,
  ) {
    for (final file in files.where((each) => _nameOf(each) == "build.yaml")) {
      final text = file.readAsStringSync();
      final factories = [
        for (final match in _builderNames.allMatches(text))
          ...RegExp(r"\w+").allMatches(match.group(1)!).map((e) => e.group(0)!),
      ];
      for (final match in _builderImport.allMatches(text)) {
        for (final pubspec in pubspecs) {
          final isNamed = pubspec
              .readAsStringSync()
              .split("\n")
              .contains("name: ${match.group(1)}");
          if (!isNamed) continue;
          final path = File.fromUri(
            pubspec.parent.uri.resolve("lib/${match.group(2)}"),
          ).path;
          usedFiles.add(path);
          for (final factory in factories) {
            usage.addUse(Usage.outside, "$path#$factory");
          }
        }
      }
    }
  }
}

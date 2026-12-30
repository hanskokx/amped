// Fails when converted code breaks one of the code rules.
//
// Run from the repository root, after `flutter pub get` (it resolves the
// workspace with the analyzer package, so it needs the package config):
//
//     dart run tool/ci/check_code_rules.dart
//
// The rules are in docs/architecture.md ("Code rules") and
// docs/errors-and-logging.md ("Logging"). Reported, in the files under
// [converted]:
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
// its documentation and annotations. For the length of a file it is the file's
// first line. The reason is required.
import "dart:io";

import "package:analyzer/dart/analysis/analysis_context_collection.dart";
import "package:analyzer/dart/analysis/results.dart";
import "package:analyzer/dart/ast/ast.dart";
import "package:analyzer/dart/ast/token.dart";
import "package:analyzer/dart/ast/visitor.dart";
import "package:analyzer/dart/element/element.dart";

import "check_localizations.dart"
    show includedPaths, packageDirs, productionFiles;

/// The folders and files that follow the rules, relative to the root. The list
/// only grows. An entry that matches no file fails the check.
const Set<String> converted = <String>{};

/// The files whose code may look things up and hand them down: the entry
/// points and what registers the services.
const Set<String> compositionRoots = <String>{
  "lib/main.dart",
  "lib/src/app/app_injector.dart",
  "lib/src/app/desktop_services.dart",
  "lib/src/mobile/background_refresh.dart",
  "lib/src/mobile/mobile_app.dart",
  "lib/src/mobile/mobile_services.dart",
};

/// The most lines a file may have.
const int maxLines = 500;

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
};

/// A comment that lets the line below it through.
final RegExp _allowance = RegExp(r"^//\s*code-rules:\s*allowed\s*\(\s*[^\s)]");

/// One place that breaks a rule.
class Finding {
  const Finding(this.path, this.line, this.rule);

  final String path;
  final int line;

  /// The rule's name, a key of [remedies].
  final String rule;

  @override
  String toString() => "$path:$line: $rule";
}

class _Visitor extends RecursiveAstVisitor<void> {
  _Visitor(this.path, this.unit);

  final String path;
  final ResolvedUnitResult unit;
  final List<Finding> found = <Finding>[];
  late final List<String> _lines = unit.content.split("\n");

  int _lineOf(int offset) => unit.lineInfo.getLocation(offset).lineNumber;

  void _report(AstNode node, String rule) {
    final start = node is AnnotatedNode
        ? node.firstTokenAfterCommentAndMetadata.offset
        : node.offset;
    final line = _lineOf(start);
    // The node's own documentation and annotations are looked past.
    final firstLine = _lineOf(node.offset);
    for (var i = line - 2; i >= 0; i--) {
      final text = _lines[i].trim();
      if (_allowance.hasMatch(text)) return;
      if (i + 1 < firstLine && !text.startsWith("//")) break;
    }
    found.add(Finding(path, line, rule));
  }

  void _checkLength() {
    final count = _lines.last.isEmpty ? _lines.length - 1 : _lines.length;
    if (count <= maxLines || _allowance.hasMatch(_lines.first.trim())) return;
    found.add(Finding(path, maxLines + 1, "file-length"));
  }

  // Log messages.

  static bool _isFrom(Element? element, String package) {
    final uri = element?.library?.uri;
    return uri != null &&
        uri.scheme == "package" &&
        uri.pathSegments.first == package;
  }

  /// Whether callers of a helper are told to give [parameter] a constant.
  static bool _isMarked(FormalParameterElement parameter) =>
      parameter.metadata.hasMustBeConst &&
      parameter.type.isDartCoreString &&
      // A closure's callers are not known, so the mark says nothing there.
      (parameter.enclosingElement?.name ?? "").isNotEmpty;

  /// Whether [parameter] is the text of `Arcane.log`, of the logger behind it,
  /// of another function that logs, or of a helper that passes it on.
  static bool _isMessage(FormalParameterElement parameter) {
    if (_isMarked(parameter)) return true;
    final function = parameter.enclosingElement;
    return switch ((function?.name, parameter.name)) {
      ("log", "message") =>
        function?.library?.uri.toString() == "dart:developer" ||
            const {
                  "Arcane",
                  "ArcaneLogger",
                }.contains(function?.enclosingElement?.name) &&
                _isFrom(function, "arcane_framework"),
      ("debugPrintStack", "label") => _isFrom(function, "flutter"),
      _ => false,
    };
  }

  static bool _isConstant(Expression message) {
    if (message is SimpleIdentifier) {
      final element = message.element;
      if (element is FormalParameterElement && _isMarked(element)) return true;
    }
    return message.computeConstantValue()?.value != null;
  }

  @override
  void visitArgumentList(ArgumentList node) {
    for (final argument in node.arguments) {
      final parameter = argument.correspondingParameter?.baseElement;
      if (parameter == null || !_isMessage(parameter)) continue;
      final call = node.parent ?? node;
      if (!_isConstant(argument.argumentExpression)) {
        _report(call, "constant-message");
      }
      if (_isDrawing(call)) _report(call, "log-in-build");
    }
    super.visitArgumentList(node);
  }

  @override
  void visitSimpleIdentifier(SimpleIdentifier node) {
    final parent = node.parent;
    if (node.name == "debugPrint") {
      // An assignment's target has no element of its own.
      final assigned = node.thisOrAncestorOfType<AssignmentExpression>();
      final element = node.element ?? assigned?.writeElement;
      if (_isFrom(element, "flutter")) _report(node, "constant-message");
    } else if (parent is! MethodInvocation || parent.methodName != node) {
      final element = node.element?.baseElement;
      if (element is ExecutableElement &&
          // Also named where it is called: see [visitConstructorReference].
          element is! ConstructorElement &&
          element.formalParameters.any(_isMessage)) {
        _report(node, "constant-message");
      }
    }
    super.visitSimpleIdentifier(node);
  }

  @override
  void visitConstructorReference(ConstructorReference node) {
    final constructor = node.constructorName.element?.baseElement;
    if (constructor?.formalParameters.any(_isMessage) ?? false) {
      _report(node, "constant-message");
    }
    super.visitConstructorReference(node);
  }

  /// `super.message` passes the message on without an argument list.
  @override
  void visitSuperFormalParameter(SuperFormalParameter node) {
    final parameter = node.declaredFragment?.element;
    if (parameter is SuperFormalParameterElement && !_isMarked(parameter)) {
      final forwardedTo = parameter.superConstructorParameter?.baseElement;
      if (forwardedTo != null && _isMessage(forwardedTo)) {
        _report(node, "constant-message");
      }
    }
    super.visitSuperFormalParameter(node);
  }

  /// Names in a comment, or in an import's `show`, use nothing.
  @override
  void visitComment(Comment node) {}

  @override
  void visitShowCombinator(ShowCombinator node) {}

  @override
  void visitHideCombinator(HideCombinator node) {}

  /// Whether [method] draws: a widget's or state's `build`, or the `paint` of a
  /// painter or a render object.
  static bool _draws(MethodDeclaration method) {
    final contexts = switch (method.name.lexeme) {
      "build" => const {"BuildContext"},
      "paint" => const {"Canvas", "PaintingContext"},
      _ => const <String>{},
    };
    final parameters = method.declaredFragment?.element.formalParameters;
    return parameters != null &&
        parameters.any((each) => contexts.contains(each.type.element?.name));
  }

  /// Whether [call] runs while a widget is built or painted. A closure given to
  /// an argument such as `onTap` runs later, on an event; one given to a
  /// `builder` draws, wherever it is in the method.
  static bool _isDrawing(AstNode call) {
    var inClosure = false;
    var decided = false;
    for (AstNode? node = call; node != null; node = node.parent) {
      if (node is FunctionExpression) inClosure = true;
      if (node is MethodDeclaration) return _draws(node);
      if (node is NamedArgument && inClosure && !decided) {
        final name = node.name.lexeme;
        if (RegExp("^on[A-Z]").hasMatch(name)) return false;
        decided = name == "builder" || name.endsWith("Builder");
      }
    }
    return false;
  }

  // Declarations.

  static bool _isPublic(Token? name) =>
      name == null || !name.lexeme.startsWith("_");

  void _checkDoc(AnnotatedNode node) {
    final lines = node.documentationComment?.tokens ?? const <Token>[];
    final says = lines.any(
      (line) => line.lexeme.replaceFirst("///", "").trim().isNotEmpty,
    );
    if (!says) _report(node, "missing-doc");
  }

  /// The private types that a public one of the library takes members from.
  late final Set<InterfaceElement> _inherited = {
    for (final type in <InterfaceElement>[
      ...unit.libraryElement.classes,
      ...unit.libraryElement.enums,
      ...unit.libraryElement.mixins,
      ...unit.libraryElement.extensionTypes,
    ])
      if (!type.isPrivate)
        for (final supertype in type.allSupertypes)
          if (supertype.element.isPrivate) supertype.element,
  };

  /// Checks [type] and, when they can be reached elsewhere, its members.
  void _checkType(CompilationUnitMember type) {
    _checkDoc(type);
    final (Token? name, List<ClassMember> members) = switch (type) {
      ClassDeclaration(:final namePart, :final body) => (
        namePart.typeName,
        body.members,
      ),
      EnumDeclaration(:final namePart, :final body) => (
        namePart.typeName,
        body.members,
      ),
      MixinDeclaration(:final name, :final body) => (name, body.members),
      ExtensionDeclaration(:final name, :final body) => (name, body.members),
      ExtensionTypeDeclaration(:final namePart, :final body) => (
        namePart.typeName,
        body.members,
      ),
      _ => (null, const <ClassMember>[]),
    };
    if (name == null) return;
    final isPublic = _isPublic(name);
    if (!isPublic && !_inherited.contains(type.declaredFragment?.element)) {
      return;
    }
    if (type is EnumDeclaration) type.body.constants.forEach(_checkDoc);
    if (type is ClassDeclaration) _checkDeclaredFields(type.namePart);
    if (type is EnumDeclaration) _checkDeclaredFields(type.namePart);
    final getters = <String>{
      for (final member in members)
        if (member is MethodDeclaration && member.isGetter) member.name.lexeme,
    };
    for (final member in members) {
      // Constructors and static members are not inherited.
      final reachable = isPublic || _isInheritable(member);
      if (reachable && _needsDoc(member, getters)) _checkDoc(member);
    }
  }

  /// Checks the fields that a primary constructor declares.
  void _checkDeclaredFields(ClassNamePart namePart) {
    if (namePart is! PrimaryConstructorDeclaration) return;
    for (final parameter in namePart.formalParameters.parameters) {
      if (parameter.constFinalOrVarKeyword != null &&
          _isPublic(parameter.name) &&
          !_overrides(parameter)) {
        _checkDoc(parameter);
      }
    }
  }

  static bool _overrides(AnnotatedNode node) =>
      node.metadata.any((annotation) => annotation.name.name == "override");

  static bool _isInheritable(ClassMember member) => switch (member) {
    FieldDeclaration(:final isStatic) => !isStatic,
    MethodDeclaration(:final isStatic) => !isStatic,
    _ => false,
  };

  static bool _needsDoc(ClassMember member, Set<String> getters) =>
      !_overrides(member) &&
      switch (member) {
        ConstructorDeclaration(:final name) => _isPublic(name),
        FieldDeclaration(:final fields) => fields.variables.any(
          (variable) => _isPublic(variable.name),
        ),
        MethodDeclaration(:final name, :final isSetter) =>
          _isPublic(name) && !(isSetter && getters.contains(name.lexeme)),
        PrimaryConstructorBody() => false,
      };

  @override
  void visitCompilationUnit(CompilationUnit node) {
    _checkLength();
    for (final declaration in node.declarations) {
      switch (declaration) {
        case FunctionDeclaration(:final name) when name.lexeme == "main":
          break;
        case FunctionDeclaration() || TopLevelVariableDeclaration():
          _report(declaration, "top-level");
        default:
          _checkType(declaration);
      }
    }
    super.visitCompilationUnit(node);
  }
}

/// The rules that [unit], at [path], breaks, in the order of the file.
List<Finding> check(String path, ResolvedUnitResult unit) {
  final visitor = _Visitor(path, unit);
  unit.unit.accept(visitor);
  return visitor.found..sort((a, b) => a.line.compareTo(b.line));
}

bool _matches(String entry, String path) =>
    path == entry || path.startsWith("$entry/");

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
    if (converted.any((entry) => _matches(entry, path))) files[path] = file;
  }
  return files;
}

/// The entries of [converted] that name none of the files at [paths].
List<String> staleEntries(Iterable<String> paths, Set<String> converted) => [
  for (final entry in converted)
    if (!paths.any((path) => _matches(entry, path))) entry,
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

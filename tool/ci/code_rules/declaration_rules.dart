import "package:analyzer/dart/ast/ast.dart";
import "package:analyzer/dart/ast/token.dart";
import "package:analyzer/dart/element/element.dart";

import "rule.dart";

/// The most lines a file may have.
const int maxLines = 500;

/// `file-length`, `top-level` and `missing-doc`.
class DeclarationRules extends Rule {
  DeclarationRules(super.path, super.unit);

  void _checkLength() {
    final count = lines.last.isEmpty ? lines.length - 1 : lines.length;
    if (count <= maxLines || allowance.hasMatch(lines.first.trim())) return;
    found.add(Finding(path, maxLines + 1, "file-length"));
  }

  static bool _isPublic(Token? name) =>
      name == null || !name.lexeme.startsWith("_");

  void _checkDoc(AnnotatedNode node) {
    final lines = node.documentationComment?.tokens ?? const <Token>[];
    final says = lines.any(
      (line) => line.lexeme.replaceFirst("///", "").trim().isNotEmpty,
    );
    if (!says) report(node, "missing-doc");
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
          report(declaration, "top-level");
        default:
          _checkType(declaration);
      }
    }
    super.visitCompilationUnit(node);
  }
}

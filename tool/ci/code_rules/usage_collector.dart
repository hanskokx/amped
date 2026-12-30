import "package:analyzer/dart/analysis/results.dart";
import "package:analyzer/dart/ast/ast.dart";
import "package:analyzer/dart/ast/visitor.dart";
import "package:analyzer/dart/element/element.dart";
import "package:analyzer/dart/element/type.dart";

import "rule.dart";
import "usage.dart";

/// Whether the file at a path, as the system writes it, is in the workspace.
typedef InWorkspace = bool Function(String path);

/// Reads one file for what it declares and what it refers to.
class UsageCollector extends RecursiveAstVisitor<void> {
  UsageCollector(
    this.usage,
    this.unit, {
    required this.path,
    required this.converted,
    required this.generated,
    required this.inWorkspace,
  });

  final Usage usage;
  final ResolvedUnitResult unit;

  /// The file's path, relative to the root.
  final String path;

  /// Whether what the file declares is judged. The code of one that is not
  /// counts as used.
  final bool converted;

  final bool generated;
  final InWorkspace inWorkspace;

  late final List<String> _lines = unit.content.split("\n");
  String _user = Usage.outside;

  // Keys.

  static String? _pathOf(Element element) =>
      element.firstFragment.libraryFragment?.source.fullName;

  /// The key of [element], or null for one that is local to a function or
  /// that the workspace does not declare.
  String? _keyOf(Element? element) {
    var each = element?.baseElement;
    // A field's own getter and setter are the field.
    if (each is PropertyAccessorElement && each.isOriginVariable) {
      each = each.variable.baseElement;
    }
    final owner = each?.enclosingElement;
    final isMember = owner is InstanceElement;
    if (each == null ||
        !isMember &&
            each is! InstanceElement &&
            each is! TypeAliasElement &&
            each is! TopLevelFunctionElement &&
            each is! TopLevelVariableElement &&
            !(each is PropertyAccessorElement && owner is LibraryElement)) {
      return null;
    }
    final file = _pathOf(each);
    if (file == null || !inWorkspace(file)) return null;
    final name = switch (each) {
      ConstructorElement() => "new ${each.name}",
      SetterElement() => "${each.name}=",
      // Two in a file can both be without a name.
      ExtensionElement(name: null) => "extension@${each.firstFragment.offset}",
      _ => each.name,
    };
    if (!isMember) return "$file#$name";
    final ownerKey = _keyOf(owner);
    return ownerKey == null ? null : "$ownerKey.$name";
  }

  void _use(Element? element) {
    final key = _keyOf(element);
    if (key != null) usage.addUse(_user, key);
  }

  /// Notes a use of [name] on [target], when it is not known what that is.
  void _useName(Expression? target, String name) {
    final type = target?.staticType;
    if (type is DynamicType || type is InvalidType) {
      usage.addNameUse(_user, name);
    }
  }

  // Declarations.

  static bool _hasMark(Element? element, String name) =>
      element != null &&
      element.metadata.annotations.any((annotation) {
        final value = annotation.element;
        return value?.name == name && isFrom(value, "meta");
      });

  static bool _isEntryPoint(Element element) =>
      element is TopLevelFunctionElement && element.name == "main" ||
      element.metadata.annotations.any((annotation) {
        final value = annotation.computeConstantValue();
        return value?.type?.element?.name == "pragma" &&
            value?.getField("name")?.toStringValue() == "vm:entry-point";
      });

  /// Whether the fields of [owner] are laid out for native code.
  static bool _isNative(Element? owner) =>
      owner is InterfaceElement &&
      owner.allSupertypes.any(
        (type) =>
            const {"Struct", "Union"}.contains(type.element.name) &&
            type.element.library.uri.toString() == "dart:ffi",
      );

  /// Whether [element] is there so that nobody can make its class.
  static bool _isLock(Element element) =>
      element is ConstructorElement &&
      element.isPrivate &&
      element.formalParameters.isEmpty &&
      element.enclosingElement.constructors.length == 1;

  bool _isUsedWithOwner(Element element) {
    final owner = element.enclosingElement;
    return _hasMark(element, "visibleForTesting") ||
        _hasMark(owner, "visibleForTesting") ||
        // `jsonEncode` calls it on whatever it is given.
        element.name == "toJson" ||
        element is FieldElement && _isNative(owner) ||
        _isLock(element);
  }

  /// Reads [visit] as the code of [element], which [node] declares.
  void _declare(AnnotatedNode node, Element? element, void Function() visit) {
    final key = _keyOf(element);
    if (!converted || element == null || key == null) return visit();
    int lineOf(int offset) => unit.lineInfo.getLocation(offset).lineNumber;
    final line = lineOf(node.firstTokenAfterCommentAndMetadata.offset);
    usage.declared[key] = Declared(
      finding: Finding(path, line, "unused-declaration"),
      generated: generated,
      allowed: isAllowed(_lines, line, firstLine: lineOf(node.offset)),
      entryPoint:
          _isEntryPoint(element) ||
          element.enclosingElement is LibraryElement &&
              _hasMark(element, "visibleForTesting"),
      withOwner: _isUsedWithOwner(element),
    );
    final user = _user;
    _user = key;
    visit();
    _user = user;
  }

  void _declareType(
    AnnotatedNode node,
    Element? element,
    void Function() visit,
  ) {
    if (element is InterfaceElement) _readSlots(element);
    _declare(node, element, () {
      if (element is InterfaceElement) {
        for (final constructor in element.constructors) {
          // One that is written out is read where it is.
          if (!constructor.isOriginDeclaration)
            _use(constructor.superConstructor);
        }
      }
      visit();
    });
  }

  /// Notes which members of [type] and of its supertypes answer to one name.
  void _readSlots(InterfaceElement type) {
    final slots = <String, Set<String>>{};
    final fromOutside = <String>{};
    for (final each in [
      type,
      for (final supertype in type.allSupertypes) supertype.element,
    ]) {
      final file = _pathOf(each);
      final isOurs = file != null && inWorkspace(file);
      for (final member in <ExecutableElement>[
        ...each.getters,
        ...each.setters,
        ...each.methods,
      ]) {
        if (member.isStatic) continue;
        final name =
            "${member.isPrivate ? each.library.uri : ""} "
            "${member.name}${member is SetterElement ? "=" : ""}";
        if (!isOurs) {
          fromOutside.add(name);
        } else if (_keyOf(member) case final key?) {
          slots.putIfAbsent(name, () => <String>{}).add(key);
        }
      }
    }
    final owner = _keyOf(type);
    for (final MapEntry(key: name, value: keys) in slots.entries) {
      final isOutside = fromOutside.contains(name);
      if (isOutside) keys.forEach(usage.addCalledFromOutside);
      if (keys.length > 1) usage.addSlot(keys);
      if (keys.length > 1 || isOutside) {
        keys
            .where((key) => Usage.ownerOf(key) == owner)
            .forEach(usage.addOverride);
      }
    }
  }

  @override
  void visitClassDeclaration(ClassDeclaration node) => _declareType(
    node,
    node.declaredFragment?.element,
    () => super.visitClassDeclaration(node),
  );

  @override
  void visitClassTypeAlias(ClassTypeAlias node) => _declareType(
    node,
    node.declaredFragment?.element,
    () => super.visitClassTypeAlias(node),
  );

  @override
  void visitMixinDeclaration(MixinDeclaration node) => _declareType(
    node,
    node.declaredFragment?.element,
    () => super.visitMixinDeclaration(node),
  );

  @override
  void visitEnumDeclaration(EnumDeclaration node) => _declareType(
    node,
    node.declaredFragment?.element,
    () => super.visitEnumDeclaration(node),
  );

  @override
  void visitExtensionTypeDeclaration(ExtensionTypeDeclaration node) =>
      _declareType(
        node,
        node.declaredFragment?.element,
        () => super.visitExtensionTypeDeclaration(node),
      );

  @override
  void visitExtensionDeclaration(ExtensionDeclaration node) => _declareType(
    node,
    node.declaredFragment?.element,
    () => super.visitExtensionDeclaration(node),
  );

  @override
  void visitFunctionTypeAlias(FunctionTypeAlias node) => _declare(
    node,
    node.declaredFragment?.element,
    () => super.visitFunctionTypeAlias(node),
  );

  @override
  void visitGenericTypeAlias(GenericTypeAlias node) => _declare(
    node,
    node.declaredFragment?.element,
    () => super.visitGenericTypeAlias(node),
  );

  @override
  void visitFunctionDeclaration(FunctionDeclaration node) {
    // One in a function's body is part of it.
    if (node.parent is! CompilationUnit) {
      return super.visitFunctionDeclaration(node);
    }
    _declare(
      node,
      node.declaredFragment?.element,
      () => super.visitFunctionDeclaration(node),
    );
  }

  @override
  void visitMethodDeclaration(MethodDeclaration node) => _declare(
    node,
    node.declaredFragment?.element,
    () => super.visitMethodDeclaration(node),
  );

  @override
  void visitConstructorDeclaration(ConstructorDeclaration node) {
    final element = node.declaredFragment?.element;
    _declare(node, element, () {
      _use(element?.superConstructor);
      super.visitConstructorDeclaration(node);
    });
  }

  @override
  void visitEnumConstantDeclaration(EnumConstantDeclaration node) {
    final element = node.declaredFragment?.element;
    final values = _keyOf(element?.enclosingElement);
    final key = _keyOf(element);
    if (values != null && key != null) usage.addUse("$values.values", key);
    _declare(node, element, () {
      _use(node.constructorElement);
      super.visitEnumConstantDeclaration(node);
    });
  }

  /// Each of [variables] has the annotations and the type that [node] gives
  /// them all.
  void _declareVariables(
    AnnotatedNode node,
    VariableDeclarationList variables,
  ) {
    for (final variable in variables.variables) {
      _declare(node, variable.declaredFragment?.element, () {
        node.metadata.accept(this);
        variables.type?.accept(this);
        variable.initializer?.accept(this);
      });
    }
  }

  @override
  void visitFieldDeclaration(FieldDeclaration node) =>
      _declareVariables(node, node.fields);

  @override
  void visitTopLevelVariableDeclaration(TopLevelVariableDeclaration node) =>
      _declareVariables(node, node.variables);

  // References.

  /// Names in a comment, or in a `show`, use nothing.
  @override
  void visitComment(Comment node) {}

  @override
  void visitShowCombinator(ShowCombinator node) {}

  @override
  void visitHideCombinator(HideCombinator node) {}

  @override
  void visitSimpleIdentifier(SimpleIdentifier node) => _use(node.element);

  @override
  void visitNamedType(NamedType node) {
    _use(node.element);
    super.visitNamedType(node);
  }

  @override
  void visitExtensionOverride(ExtensionOverride node) {
    _use(node.element);
    super.visitExtensionOverride(node);
  }

  @override
  void visitAnnotation(Annotation node) {
    _use(node.element);
    super.visitAnnotation(node);
  }

  @override
  void visitConstructorName(ConstructorName node) {
    _use(node.element);
    super.visitConstructorName(node);
  }

  @override
  void visitDotShorthandConstructorInvocation(
    DotShorthandConstructorInvocation node,
  ) {
    _use(node.element);
    super.visitDotShorthandConstructorInvocation(node);
  }

  @override
  void visitRedirectingConstructorInvocation(
    RedirectingConstructorInvocation node,
  ) {
    _use(node.element);
    super.visitRedirectingConstructorInvocation(node);
  }

  @override
  void visitSuperConstructorInvocation(SuperConstructorInvocation node) {
    _use(node.element);
    super.visitSuperConstructorInvocation(node);
  }

  /// Giving a field its first value is no use of it, as with `this.field`.
  @override
  void visitConstructorFieldInitializer(ConstructorFieldInitializer node) =>
      node.expression.accept(this);

  @override
  void visitPatternField(PatternField node) {
    _use(node.element);
    super.visitPatternField(node);
  }

  @override
  void visitRelationalPattern(RelationalPattern node) {
    _use(node.element);
    super.visitRelationalPattern(node);
  }

  @override
  void visitFunctionExpressionInvocation(FunctionExpressionInvocation node) {
    _use(node.element);
    super.visitFunctionExpressionInvocation(node);
  }

  @override
  void visitImplicitCallReference(ImplicitCallReference node) {
    _use(node.element);
    super.visitImplicitCallReference(node);
  }

  @override
  void visitBinaryExpression(BinaryExpression node) {
    _use(node.element);
    _useName(node.leftOperand, node.operator.lexeme);
    super.visitBinaryExpression(node);
  }

  @override
  void visitIndexExpression(IndexExpression node) {
    _use(node.element);
    _useName(node.realTarget, "[]");
    _useName(node.realTarget, "[]=");
    super.visitIndexExpression(node);
  }

  void _useAssigned(CompoundAssignmentExpression node) {
    _use(node.readElement);
    _use(node.writeElement);
  }

  @override
  void visitAssignmentExpression(AssignmentExpression node) {
    _use(node.element);
    _useAssigned(node);
    super.visitAssignmentExpression(node);
  }

  @override
  void visitPrefixExpression(PrefixExpression node) {
    _use(node.element);
    _useAssigned(node);
    super.visitPrefixExpression(node);
  }

  @override
  void visitPostfixExpression(PostfixExpression node) {
    _use(node.element);
    _useAssigned(node);
    super.visitPostfixExpression(node);
  }

  void _useMemberName(Expression? target, SimpleIdentifier name) {
    _useName(target, name.name);
    if (name.inSetterContext()) _useName(target, "${name.name}=");
  }

  @override
  void visitMethodInvocation(MethodInvocation node) {
    _useMemberName(node.realTarget, node.methodName);
    super.visitMethodInvocation(node);
  }

  @override
  void visitPropertyAccess(PropertyAccess node) {
    _useMemberName(node.realTarget, node.propertyName);
    super.visitPropertyAccess(node);
  }

  @override
  void visitPrefixedIdentifier(PrefixedIdentifier node) {
    _useMemberName(node.prefix, node.identifier);
    super.visitPrefixedIdentifier(node);
  }
}

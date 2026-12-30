import "package:analyzer/dart/ast/ast.dart";
import "package:analyzer/dart/ast/visitor.dart";
import "package:analyzer/dart/element/element.dart";
import "package:analyzer/dart/element/type.dart";

import "rule.dart";

/// `throw`, `catch` and `discarded-result`.
class ResultRules extends Rule {
  ResultRules(super.path, super.unit);

  // Exceptions.

  static bool _isDart(Element? element, String library) =>
      element?.library?.uri.toString() == "dart:$library";

  /// Whether [type] is, or implements, the class [name] of `dart:core`.
  static bool _isCore(DartType? type, String name) {
    final element = type?.element;
    return element is InterfaceElement &&
        [element.thisType, ...element.allSupertypes].any(
          (each) => each.element.name == name && _isDart(each.element, "core"),
        );
  }

  /// Whether [type] is Dart's `Error`, which says that the code is wrong.
  static bool _isBug(DartType? type) => _isCore(type, "Error");

  /// Finds [call] when the error it gives a future, the first of [arguments],
  /// is an exception. One of an unknown type may be passed on from elsewhere.
  void _checkFailure(AstNode call, ArgumentList arguments) {
    final error = arguments.arguments.firstOrNull?.argumentExpression;
    if (_isCore(error?.staticType, "Exception")) report(call, "throw");
  }

  void _checkConstructor(
    AstNode node,
    ConstructorElement? constructor,
    ArgumentList arguments,
  ) {
    if (constructor?.name == "error" &&
        constructor?.enclosingElement.name == "Future" &&
        _isDart(constructor, "async")) {
      _checkFailure(node, arguments);
    }
  }

  @override
  void visitInstanceCreationExpression(InstanceCreationExpression node) {
    _checkConstructor(node, node.constructorName.element, node.argumentList);
    super.visitInstanceCreationExpression(node);
  }

  @override
  void visitDotShorthandConstructorInvocation(
    DotShorthandConstructorInvocation node,
  ) {
    _checkConstructor(node, node.element, node.argumentList);
    super.visitDotShorthandConstructorInvocation(node);
  }

  @override
  void visitThrowExpression(ThrowExpression node) {
    if (!_isBug(node.expression.staticType)) report(node, "throw");
    super.visitThrowExpression(node);
  }

  @override
  void visitCatchClause(CatchClause node) {
    if (!_returnsResult(node)) report(node, "catch");
    super.visitCatchClause(node);
  }

  /// What the innermost function around [node] returns, or null in a
  /// constructor.
  static DartType? _returnTypeAround(AstNode node) {
    for (AstNode? each = node.parent; each != null; each = each.parent) {
      if (each is ConstructorDeclaration) return null;
      if (each is MethodDeclaration || each is FunctionExpression) {
        return _returnTypeOf(each);
      }
    }
    return null;
  }

  static DartType? _returnTypeOf(AstNode function) => switch (function) {
    MethodDeclaration() => function.declaredFragment?.element.returnType,
    FunctionExpression(:final FunctionDeclaration parent) =>
      parent.declaredFragment?.element.returnType,
    FunctionExpression() => function.declaredFragment?.element.returnType,
    _ => null,
  };

  static bool _returnsResult(AstNode node) =>
      _holdsResult(_returnTypeAround(node));

  // Results.

  /// Whether [type] is a `Result`, or a future, a list or a record of them.
  static bool _holdsResult(DartType? type) {
    if (type is RecordType) {
      return [
        ...type.positionalFields,
        ...type.namedFields,
      ].any((field) => _holdsResult(field.type));
    }
    if (type is! InterfaceType) return false;
    final element = type.element;
    if ([type, ...type.allSupertypes].any(
      (each) =>
          each.element.name == "Result" && isFrom(each.element, "result_monad"),
    )) {
      return true;
    }
    return switch (element.name) {
          "Future" || "FutureOr" || "Stream" => _isDart(element, "async"),
          "Iterable" || "List" || "Set" => _isDart(element, "core"),
          _ => false,
        } &&
        type.typeArguments.any(_holdsResult);
  }

  /// Whether a function that returns [type] gives its caller nothing.
  static bool _givesNothing(DartType? type) =>
      type is VoidType ||
      type is InterfaceType &&
          _isDart(type.element, "async") &&
          type.typeArguments.any((each) => each is VoidType);

  void _checkDiscarded(Expression expression) {
    final value = expression.unParenthesized;
    // An assignment keeps it, and a cascade's calls are looked at one by one.
    if (value is AssignmentExpression || value is CascadeExpression) return;
    if (_holdsResult(value.staticType)) report(value, "discarded-result");
  }

  /// A value named `_` is there to be ignored.
  @override
  void visitVariableDeclaration(VariableDeclaration node) {
    final value = node.initializer;
    if (node.name.lexeme == "_" && value != null) _checkDiscarded(value);
    super.visitVariableDeclaration(node);
  }

  /// Whether [callback] is a closure that never reads what it is given.
  static bool _ignoresValue(Expression? callback) {
    if (callback is! FunctionExpression) return false;
    final value = callback.parameters?.parameters.firstOrNull;
    final element = value?.declaredFragment?.element;
    if (element == null) return false;
    final reads = _Reads(element);
    callback.body.accept(reads);
    return !reads.found;
  }

  @override
  void visitExpressionStatement(ExpressionStatement node) {
    _checkDiscarded(node.expression);
    super.visitExpressionStatement(node);
  }

  @override
  void visitCascadeExpression(CascadeExpression node) {
    node.cascadeSections.forEach(_checkDiscarded);
    super.visitCascadeExpression(node);
  }

  @override
  void visitExpressionFunctionBody(ExpressionFunctionBody node) {
    final function = node.parent;
    if (function != null && _givesNothing(_returnTypeOf(function))) {
      _checkDiscarded(node.expression);
    }
    super.visitExpressionFunctionBody(node);
  }

  @override
  void visitMethodInvocation(MethodInvocation node) {
    final function = node.methodName.element;
    if (node.methodName.name == "throwWithStackTrace" &&
        _isDart(function, "core")) {
      final thrown = node.argumentList.arguments.first.argumentExpression;
      if (!_isBug(thrown.staticType)) report(node, "throw");
    }
    if (_isDart(function, "async")) {
      switch (node.methodName.name) {
        case "unawaited":
          for (final argument in node.argumentList.arguments) {
            _checkDiscarded(argument.argumentExpression);
          }
        case "ignore":
          if (node.realTarget case final future?) _checkDiscarded(future);
        case "completeError":
          _checkFailure(node, node.argumentList);
        case "then":
          final arguments = node.argumentList.arguments;
          final callback = arguments
              .where((each) => each is! NamedArgument)
              .firstOrNull;
          if (_holdsResult(node.realTarget?.staticType) &&
              _ignoresValue(callback?.argumentExpression)) {
            report(node, "discarded-result");
          }
          final handlesError = arguments.any(
            (each) =>
                each is NamedArgument &&
                each.name.lexeme == "onError" &&
                each.argumentExpression is! NullLiteral,
          );
          if (handlesError) _checkHandler(node);
        // A stream's `listen(onError:)` is let through: it is often the only
        // way to be told of an error.
        case "catchError" || "onError" || "handleError":
          _checkHandler(node);
      }
    }
    super.visitMethodInvocation(node);
  }

  /// Finds [call], which handles an error, unless a `Result` comes of it.
  void _checkHandler(MethodInvocation call) {
    if (!_holdsResult(call.staticType) && !_returnsResult(call)) {
      report(call, "catch");
    }
  }

  /// A function given as a callback whose caller expects nothing back.
  @override
  void visitArgumentList(ArgumentList node) {
    for (final argument in node.arguments) {
      final given = argument.argumentExpression.staticType;
      final expected = argument.correspondingParameter?.type;
      if (given is FunctionType &&
          expected is FunctionType &&
          _givesNothing(expected.returnType) &&
          _holdsResult(given.returnType)) {
        report(argument, "discarded-result");
      }
    }
    super.visitArgumentList(node);
  }
}

/// Looks for a use of [parameter].
class _Reads extends RecursiveAstVisitor<void> {
  _Reads(this.parameter);

  final FormalParameterElement parameter;
  bool found = false;

  @override
  void visitSimpleIdentifier(SimpleIdentifier node) {
    if (node.element == parameter) found = true;
  }
}

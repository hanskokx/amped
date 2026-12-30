import "package:analyzer/dart/ast/ast.dart";
import "package:analyzer/dart/element/element.dart";
import "package:analyzer/dart/element/type.dart";

import "rule.dart";

/// `throw`, `catch` and `discarded-result`.
class ResultRules extends Rule {
  ResultRules(super.path, super.unit);

  // Exceptions.

  static bool _isDart(Element? element, String library) =>
      element?.library?.uri.toString() == "dart:$library";

  /// Whether [type] is Dart's `Error`, which says that the code is wrong.
  static bool _isBug(DartType? type) {
    final element = type?.element;
    return element is InterfaceElement &&
        [element.thisType, ...element.allSupertypes].any(
          (each) =>
              each.element.name == "Error" && _isDart(each.element, "core"),
        );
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
        case "catchError" || "onError":
          if (function?.enclosingElement?.name != "Stream" &&
              !_returnsResult(node)) {
            report(node, "catch");
          }
      }
    }
    super.visitMethodInvocation(node);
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

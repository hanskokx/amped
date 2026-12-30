import "package:analyzer/dart/ast/ast.dart";
import "package:analyzer/dart/element/element.dart";

import "rule.dart";

/// `constant-message` and `log-in-build`.
class LoggingRules extends Rule {
  LoggingRules(super.path, super.unit);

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
                isFrom(function, "arcane_framework"),
      ("debugPrintStack", "label") => isFrom(function, "flutter"),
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
        report(call, "constant-message");
      }
      if (_isDrawing(call)) report(call, "log-in-build");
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
      if (isFrom(element, "flutter")) report(node, "constant-message");
    } else if (parent is! MethodInvocation || parent.methodName != node) {
      final element = node.element?.baseElement;
      if (element is ExecutableElement &&
          // Also named where it is called: see [visitConstructorReference].
          element is! ConstructorElement &&
          element.formalParameters.any(_isMessage)) {
        report(node, "constant-message");
      }
    }
    super.visitSimpleIdentifier(node);
  }

  @override
  void visitConstructorReference(ConstructorReference node) {
    final constructor = node.constructorName.element?.baseElement;
    if (constructor?.formalParameters.any(_isMessage) ?? false) {
      report(node, "constant-message");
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
        report(node, "constant-message");
      }
    }
    super.visitSuperFormalParameter(node);
  }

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
}

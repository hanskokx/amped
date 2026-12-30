import "package:analyzer/dart/ast/ast.dart";
import "package:analyzer/dart/element/element.dart";

import "rule.dart";

/// The package that has the controls. It builds them from each other, and names
/// only the outermost.
const String controlsPackage = "packages/core/amped_platform_ui";

/// `log-name`, in a file outside [controlsPackage].
class LogNameRule extends Rule {
  LogNameRule(super.path, super.unit);

  /// The parameters that name a control in the log.
  static const _names = {"logName", "actionLogName"};

  /// A handler of the user's action. The parameter behind a private field
  /// starts with an underscore.
  static final _handler = RegExp("^_?on[A-Z]");

  /// Handlers of something other than using the control.
  static const _notUses = {"onTapOutside"};

  static bool _isHandler(String? name) =>
      name != null && _handler.hasMatch(name) && !_notUses.contains(name);

  void _check(AstNode call, Element? called, ArgumentList arguments) {
    if (called is! ExecutableElement) return;
    final type = called is ConstructorElement ? called.enclosingElement : null;
    if (type?.name == "RadioGroup" && isFrom(type, "flutter")) {
      report(call, "log-name");
      return;
    }
    final parameters = called.formalParameters.where((each) => each.isNamed);
    if (!parameters.any((each) => _names.contains(each.name))) return;
    final given = {
      for (final argument in arguments.arguments)
        if (argument is NamedArgument &&
            argument.argumentExpression is! NullLiteral)
          argument.name.lexeme,
    };
    if (given.any(_names.contains)) return;
    // The menu it is in logs the value.
    if (type?.name == "PlatformPopupMenuItem" && given.contains("value")) {
      return;
    }
    // One that has no handler to give, such as a menu that returns the choice,
    // is always used.
    if (given.any(_isHandler) ||
        !parameters.any((each) => _isHandler(each.name))) {
      report(call, "log-name");
    }
  }

  /// Whether [name] is fixed: a constant, or what a widget or helper was given
  /// as its own `logName`, which is held to this where it is given.
  static bool _isFixed(Expression name) {
    if (name.computeConstantValue()?.value != null) return true;
    final element = switch (name.unParenthesized) {
      SimpleIdentifier(:final element) => element,
      PrefixedIdentifier(:final identifier) => identifier.element,
      PropertyAccess(:final propertyName) => propertyName.element,
      _ => null,
    }?.baseElement;
    return _names.contains(element?.name) &&
        switch (element) {
          FormalParameterElement() => true,
          // A field, and not a getter that may make the name up.
          GetterElement() => element.isOriginVariable,
          _ => false,
        };
  }

  @override
  void visitArgumentList(ArgumentList node) {
    for (final argument in node.arguments) {
      if (_names.contains(argument.correspondingParameter?.name) &&
          !_isFixed(argument.argumentExpression)) {
        report(argument, "log-name");
      }
    }
    super.visitArgumentList(node);
  }

  @override
  void visitInstanceCreationExpression(InstanceCreationExpression node) {
    _check(node, node.constructorName.element, node.argumentList);
    super.visitInstanceCreationExpression(node);
  }

  @override
  void visitDotShorthandConstructorInvocation(
    DotShorthandConstructorInvocation node,
  ) {
    _check(node, node.element, node.argumentList);
    super.visitDotShorthandConstructorInvocation(node);
  }

  @override
  void visitMethodInvocation(MethodInvocation node) {
    _check(node, node.methodName.element, node.argumentList);
    super.visitMethodInvocation(node);
  }
}

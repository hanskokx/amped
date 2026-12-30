import "package:analyzer/dart/ast/ast.dart";
import "package:analyzer/dart/element/element.dart";

import "rule.dart";

/// The packages that draw or place things by platform, and so may ask which
/// platform it is.
const Set<String> platformPackages = <String>{
  "packages/core/amped_platform_ui",
  "packages/core/window_dock",
};

/// `side-effect`, in a file that is not a composition root.
class SideEffectRule extends Rule {
  SideEffectRule(super.path, super.unit);

  late final bool _ownsPlatform = platformPackages.any(
    (package) => path.startsWith("$package/"),
  );

  /// The members of `Platform` that are only a character to write.
  static const _separators = {"pathSeparator", "lineTerminator"};

  /// The names a class gives the one instance of itself.
  static const _singletons = {"I", "shared", "instance"};

  /// `main` is where a program is put together, whatever file it is in.
  @override
  void visitFunctionDeclaration(FunctionDeclaration node) {
    if (node.parent is CompilationUnit && node.name.lexeme == "main") return;
    super.visitFunctionDeclaration(node);
  }

  @override
  void visitSimpleIdentifier(SimpleIdentifier node) {
    final element = (node.element ?? _assigned(node))?.baseElement;
    // Constructors are named by [visitConstructorName].
    if (element is ExecutableElement &&
        element is! ConstructorElement &&
        _isLookup(element, node)) {
      report(node, "side-effect");
    }
    super.visitSimpleIdentifier(node);
  }

  /// What [node] sets, when it is the target of an assignment.
  static Element? _assigned(SimpleIdentifier node) {
    final assignment = node.thisOrAncestorOfType<AssignmentExpression>();
    final target = switch (assignment?.leftHandSide) {
      PrefixedIdentifier(:final identifier) => identifier,
      PropertyAccess(:final propertyName) => propertyName,
      final other => other,
    };
    return target == node ? assignment?.writeElement : null;
  }

  bool _isLookup(ExecutableElement element, SimpleIdentifier node) {
    final name = node.name;
    final library = element.library.uri.toString();
    final owner = element.enclosingElement;
    if (owner is LibraryElement) {
      return isFrom(element, "path_provider") ||
          name == "injector" && isFrom(element, "amped_core") ||
          name == "defaultTargetPlatform" &&
              isFrom(element, "flutter") &&
              !_ownsPlatform;
    }
    if (name == "shuffle" && library == "dart:core") {
      final call = node.parent;
      return call is! MethodInvocation || call.argumentList.arguments.isEmpty;
    }
    if (!element.isStatic) return false;
    return switch ((library, owner?.name)) {
      ("dart:io", "Platform") => !_separators.contains(name) && !_ownsPlatform,
      ("dart:io", "Directory") => name == "systemTemp" || name == "current",
      (_, "HostPlatform") when isFrom(element, "amped_core") =>
        name == "current" && !_ownsPlatform,
      (_, "AppDirectories") when isFrom(element, "amped_storage") =>
        name == "resolve",
      (_, "PackageInfo") when isFrom(element, "package_info_plus") =>
        name == "fromPlatform",
      (_, "SharedPreferences") when isFrom(element, "shared_preferences") =>
        name == "getInstance",
      _ =>
        _singletons.contains(name) &&
            owner is! EnumElement &&
            library != "dart:ui" &&
            !isFrom(element, "flutter"),
    };
  }

  @override
  void visitConstructorName(ConstructorName node) {
    final parent = node.parent;
    _checkConstructor(
      node,
      node.element,
      parent is InstanceCreationExpression ? parent.argumentList : null,
    );
    super.visitConstructorName(node);
  }

  @override
  void visitDotShorthandConstructorInvocation(
    DotShorthandConstructorInvocation node,
  ) {
    _checkConstructor(node, node.element, node.argumentList);
    super.visitDotShorthandConstructorInvocation(node);
  }

  void _checkConstructor(
    AstNode node,
    ConstructorElement? constructor,
    ArgumentList? arguments,
  ) {
    final isLookup = switch ((
      constructor?.library.uri.toString(),
      constructor?.enclosingElement.name,
      constructor?.name,
    )) {
      ("dart:core", "DateTime", "now" || "timestamp") => true,
      ("dart:math", "Random", "secure") => true,
      // With a seed, it gives the same numbers each time.
      ("dart:math", "Random", _) => arguments?.arguments.isEmpty ?? true,
      (_, "SharedPreferencesAsync", _) => isFrom(
        constructor,
        "shared_preferences",
      ),
      (_, "DeviceInfoPlugin", _) => isFrom(constructor, "device_info_plus"),
      _ => false,
    };
    if (isLookup) report(node, "side-effect");
  }
}

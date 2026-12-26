import "dart:io";

import "package:analyzer/dart/analysis/analysis_context_collection.dart";
import "package:analyzer/dart/analysis/results.dart";
import "package:analyzer/dart/ast/ast.dart";
import "package:analyzer/dart/ast/visitor.dart";

import "check_localizations.dart" show includedPaths, productionFiles;
import "check_platform_widgets.dart";

class _Args extends RecursiveAstVisitor<void> {
  _Args(this.wanted, this.result, this.out);
  final Set<String> wanted;
  final ResolvedUnitResult result;
  final List<String> out;

  void _take(AstNode node, ArgumentList args) {
    final line = result.lineInfo.getLocation(node.offset).lineNumber;
    var head = node.toSource();
    head = head.substring(0, head.indexOf("("));
    final names = [
      for (final a in args.arguments) a is NamedArgument ? a.name.lexeme : "#",
    ];
    out.add("$line|$head|${names.join(",")}");
  }

  @override
  void visitInstanceCreationExpression(InstanceCreationExpression node) {
    if (wanted.contains(node.constructorName.type.name.lexeme)) {
      _take(node, node.argumentList);
    }
    super.visitInstanceCreationExpression(node);
  }

  @override
  void visitMethodInvocation(MethodInvocation node) {
    if (wanted.contains(node.methodName.name)) _take(node, node.argumentList);
    super.visitMethodInvocation(node);
  }
}

Future<void> main() async {
  final root = Directory.current;
  final prefix = "${root.path}/";
  final collection = AnalysisContextCollection(
    includedPaths: includedPaths(root),
  );
  for (final file in productionFiles(root)) {
    final path = file.path.substring(prefix.length);
    if (isExempt(path)) continue;
    final result =
        await collection
                .contextFor(file.path)
                .currentSession
                .getResolvedUnit(file.path)
            as ResolvedUnitResult;
    final found = check(path, result);
    if (found.isEmpty) continue;
    final out = <String>[];
    result.unit.accept(_Args({for (final f in found) f.control}, result, out));
    for (final line in out) {
      stdout.writeln("$path|$line");
    }
  }
  await collection.dispose();
}

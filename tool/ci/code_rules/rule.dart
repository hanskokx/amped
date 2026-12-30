import "package:analyzer/dart/analysis/results.dart";
import "package:analyzer/dart/ast/ast.dart";
import "package:analyzer/dart/ast/visitor.dart";
import "package:analyzer/dart/element/element.dart";

/// A comment that lets the line below it through.
final RegExp allowance = RegExp(r"^//\s*code-rules:\s*allowed\s*\(\s*[^\s)]");

/// One place that breaks a rule.
class Finding {
  const Finding(this.path, this.line, this.rule);

  final String path;
  final int line;

  /// The rule's name, a key of `remedies`.
  final String rule;

  @override
  String toString() => "$path:$line: $rule";
}

/// Whether [element] is declared in [package].
bool isFrom(Element? element, String package) {
  final uri = element?.library?.uri;
  return uri != null &&
      uri.scheme == "package" &&
      uri.pathSegments.first == package;
}

/// Reads the file at [path] for one or more rules, and collects what breaks
/// them.
abstract class Rule extends RecursiveAstVisitor<void> {
  Rule(this.path, this.unit);

  final String path;
  final ResolvedUnitResult unit;
  final List<Finding> found = <Finding>[];
  late final List<String> lines = unit.content.split("\n");

  int _lineOf(int offset) => unit.lineInfo.getLocation(offset).lineNumber;

  /// Notes that [node] breaks [rule], unless an allowance is above it.
  void report(AstNode node, String rule) {
    final start = node is AnnotatedNode
        ? node.firstTokenAfterCommentAndMetadata.offset
        : node.offset;
    final line = _lineOf(start);
    // The node's own documentation and annotations are looked past.
    final firstLine = _lineOf(node.offset);
    for (var i = line - 2; i >= 0; i--) {
      final text = lines[i].trim();
      if (allowance.hasMatch(text)) return;
      if (i + 1 < firstLine && !text.startsWith("//")) break;
    }
    found.add(Finding(path, line, rule));
  }

  /// Names in a comment, or in an import's `show`, use nothing.
  @override
  void visitComment(Comment node) {}

  @override
  void visitShowCombinator(ShowCombinator node) {}

  @override
  void visitHideCombinator(HideCombinator node) {}
}

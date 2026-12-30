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

/// Whether [entry] of `converted` names the file at [path], or a folder it is
/// in.
bool isUnder(String entry, String path) =>
    path == entry || path.startsWith("$entry/");

/// Whether an allowance is above the line [line], counted from 1, of [lines].
///
/// What is declared at [line] may start on an earlier one, [firstLine], with
/// its documentation and annotations, which are looked past.
bool isAllowed(List<String> lines, int line, {required int firstLine}) {
  for (var i = line - 2; i >= 0; i--) {
    final text = lines[i].trim();
    if (allowance.hasMatch(text)) return true;
    if (i + 1 < firstLine && !text.startsWith("//")) return false;
  }
  return false;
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
    if (isAllowed(lines, line, firstLine: _lineOf(node.offset))) return;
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

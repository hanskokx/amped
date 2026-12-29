import "package:markdown/markdown.dart" as md;

import "highlight.dart";
import "reference.dart";

/// A guide cut at its `{sheet:name}` lines: each part is Markdown or the name of
/// a bitmap to show.
List<({String? markdown, String? sheet})> guideParts(String markdown) {
  final List<({String? markdown, String? sheet})> parts = [];
  int from = 0;
  for (final RegExpMatch match in RegExp(r"^\{sheet:([a-z_]+)\}$", multiLine: true).allMatches(markdown)) {
    parts
      ..add((markdown: markdown.substring(from, match.start), sheet: null))
      ..add((markdown: null, sheet: match[1]));
    from = match.end;
  }
  if (from < markdown.length) parts.add((markdown: markdown.substring(from), sheet: null));
  return parts;
}

/// The HTML of a guide's Markdown, set into the page at [page]: its headings go
/// one level down, under the page's own, and a link to another guide goes to
/// where the site shows it.
String guideHtml(String markdown, {required String page}) => highlightBlocks(
  md.markdownToHtml(
    markdown
        .replaceAllMapped(RegExp("^(#{1,3}) ", multiLine: true), (m) => "#${m[1]} ")
        .replaceAllMapped(
          RegExp(r"\]\(([a-z-]+)\)"),
          (m) => "](${SkinReference.pageOf(m[1]!, from: page)}#${m[1]})",
        ),
    extensionSet: md.ExtensionSet.gitHubWeb,
  ),
);

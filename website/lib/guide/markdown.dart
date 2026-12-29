import "package:amped_website/common/links.dart";
import "package:markdown/markdown.dart" as md;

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

/// The HTML of a guide's Markdown, set into the page: its headings go one level
/// down, under the page's own, and a link to another guide goes to it on this
/// page.
/// The lines of a code block are joined by character references, for Jaspr
/// indents each new line of raw HTML, and a `pre` would show that.
String guideHtml(String markdown) => md
    .markdownToHtml(
      markdown
          .replaceAllMapped(RegExp("^(#{1,3}) ", multiLine: true), (m) => "#${m[1]} ")
          .replaceAllMapped(RegExp(r"\]\(([a-z-]+)\)"), (m) => "](${Links.skinGuide}#${m[1]})"),
      extensionSet: md.ExtensionSet.gitHubWeb,
    )
    .replaceAllMapped(
      RegExp("<pre>.*?</pre>", dotAll: true),
      (m) => m[0]!.replaceAll("\n", "&#10;"),
    );

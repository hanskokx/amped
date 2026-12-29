import "dart:convert";

import "package:amped_highlight/amped_highlight.dart";
import "package:amped_website/common/styles/colors.dart";
import "package:jaspr/dom.dart";

/// The languages the guides name their code blocks.
const Map<String, CodeLanguage> _languages = {
  "ini": CodeLanguage.ini,
  "maki": CodeLanguage.maki,
  "xml": CodeLanguage.xml,
};

/// [code] as HTML, its parts in the studio's colors: a span classed for each.
String highlightedHtml(String code, CodeLanguage language) {
  const HtmlEscape escape = HtmlEscape(HtmlEscapeMode.element);
  final StringBuffer html = StringBuffer();
  int at = 0;
  for (final CodeSpan span in language.highlight(code)) {
    html
      ..write(escape.convert(code.substring(at, span.start)))
      ..write('<span class="syn-${span.kind}">')
      ..write(escape.convert(code.substring(span.start, span.end)))
      ..write("</span>");
    at = span.end;
  }
  html.write(escape.convert(code.substring(at)));
  return html.toString();
}

/// [html] made from Markdown, with the code blocks of a known language colored.
/// Their lines are joined by character references, for Jaspr indents each new
/// line of raw HTML, and a `pre` would show that.
String highlightBlocks(String html) => html.replaceAllMapped(
  RegExp(r'<pre><code(?: class="language-(\w+)")?>(.*?)</code></pre>', dotAll: true),
  (m) {
    final CodeLanguage language = _languages[m[1]] ?? CodeLanguage.plain;
    final String code = highlightedHtml(_unescape(m[2]!), language);
    return "<pre><code>${code.replaceAll("\n", "&#10;")}</code></pre>";
  },
);

// Undoes the escapes the Markdown converter writes, the ampersand's last.
String _unescape(String html) => html
    .replaceAll("&lt;", "<")
    .replaceAll("&gt;", ">")
    .replaceAll("&quot;", '"')
    .replaceAll("&#39;", "'")
    .replaceAll("&amp;", "&");

/// The color of each kind of part.
List<StyleRule> get highlightStyles => [
  for (final MapEntry(key: kind, value: color) in AppColors.syntax.entries) css(".syn-$kind").styles(color: color),
];

import 'package:amped_preset/amped_preset.dart';
import 'package:amped_website/repository.dart';
import 'package:amped_website/studio/classes.dart';
import 'package:markdown/markdown.dart' as markdown;

/// The preset language's reference: the file the engine is documented in,
/// made into HTML for the page.
abstract class ReferenceDocument {
  static const String _folder = 'packages/amped_preset/doc';

  static String html() {
    final html = markdown.markdownToHtml(
      repositoryFile('$_folder/preset-language.md'),
      extensionSet: markdown.ExtensionSet.gitHubWeb,
    );
    // Links to other files of the repository go to them on GitHub.
    final base = Uri.parse('https://github.com/hanskokx/amped/tree/main/$_folder/');
    return withContents(html)
        .replaceAllMapped(
          RegExp('<a href="([^"#][^"]*)"'),
          (match) => '<a href="${base.resolve(match[1]!)}" target="_blank" rel="noopener"',
        )
        .replaceAllMapped(
          RegExp('<pre><code[^>]*>(.*?)</code></pre>', dotAll: true),
          (match) => '<pre><code>${keepLines(_colored(_unescape(match[1]!)))}</code></pre>',
        );
  }

  /// [html] with a table of contents before its first section, made from its
  /// headings so that the two always agree.
  static String withContents(String html) {
    final sections = <(String, List<String>)>[];
    for (final heading in RegExp('<h([23]) id="([^"]+)">(.*?)</h[23]>').allMatches(html)) {
      // A heading's own links would nest inside the entry's.
      final words = heading[3]!.replaceAll(RegExp('</?a[^>]*>'), '');
      final entry = '<a href="#${heading[2]}">$words</a>';
      if (heading[1] == '2' || sections.isEmpty) {
        sections.add((entry, []));
      } else {
        sections.last.$2.add(entry);
      }
    }
    final first = html.indexOf('<h2');
    if (first < 0) return html;
    // One line, as Jaspr indents the lines of raw HTML.
    final items = [
      for (final (entry, under) in sections)
        '<li>$entry${under.isEmpty ? '' : '<ul>${[for (final sub in under) '<li>$sub</li>'].join()}</ul>'}</li>',
    ].join();
    final contents = '<nav aria-label="Contents"><h2>Contents</h2><ul>$items</ul></nav>';
    return html.replaceRange(first, first, contents);
  }

  /// [code] as HTML, in the colors the editor gives the same text.
  static String _colored(String code) {
    final out = StringBuffer();
    var at = 0;
    for (final span in highlightPreset(code)) {
      out
        ..write(_escape(code.substring(at, span.start)))
        ..write('<span class="${StudioClasses.tokenPrefix}${span.kind.name}">')
        ..write(_escape(code.substring(span.start, span.end)))
        ..write('</span>');
      at = span.end;
    }
    return (out..write(_escape(code.substring(at)))).toString();
  }

  static String _escape(String text) => text.replaceAll('&', '&amp;').replaceAll('<', '&lt;').replaceAll('>', '&gt;');

  static String _unescape(String html) => html
      .replaceAll('&lt;', '<')
      .replaceAll('&gt;', '>')
      .replaceAll('&quot;', '"')
      .replaceAll('&#39;', "'")
      .replaceAll('&amp;', '&');
}

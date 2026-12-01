import "dart:math";

import "package:amped_update_checker/amped_update_checker.dart";
import "package:flutter/gestures.dart";
import "package:flutter/rendering.dart";
import "package:markdown/markdown.dart" as md;
import "package:material_ui/material_ui.dart";

/// The notes of [releases], written in Markdown: selectable, with their web
/// addresses as links. Each is headed by its version when there is more than
/// one.
///
/// This covers what the changelog, GitHub's release pages and the visualizer
/// language's reference use. Anything else stays as it is written.
class ReleaseNotesView extends StatefulWidget {
  const ReleaseNotesView({
    required this.releases,
    required this.onOpenLink,
    super.key,
  });

  final List<ReleaseNotes> releases;
  final ValueChanged<Uri> onOpenLink;

  @override
  State<ReleaseNotesView> createState() => _ReleaseNotesViewState();
}

class _ReleaseNotesViewState extends State<ReleaseNotesView> {
  /// The links' tap recognizers, by address.
  final Map<String, TapGestureRecognizer> _taps = {};

  /// Each release's notes, parsed.
  late List<List<md.Node>> _documents = _parse();

  @override
  void didUpdateWidget(ReleaseNotesView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.releases != widget.releases) _documents = _parse();
  }

  @override
  void dispose() {
    for (final tap in _taps.values) {
      tap.dispose();
    }
    super.dispose();
  }

  static final _comment = RegExp("<!--.*?-->", dotAll: true);
  static final _key = RegExp("<kbd>(.*?)</kbd>");

  List<List<md.Node>> _parse() => [
    for (final release in widget.releases)
      md.Document(
        // The other HTML in the notes: comments are hidden, and keys are set
        // as code.
        extensionSet: md.ExtensionSet(
          const [md.FencedCodeBlockSyntax(), md.TableSyntax()],
          [md.StrikethroughSyntax(), md.AutolinkExtensionSyntax()],
        ),
        encodeHtml: false,
      ).parse(
        release.notes
            .replaceAll(_comment, "")
            .replaceAllMapped(_key, (match) => "`${match[1]}`"),
      ),
  ];

  TapGestureRecognizer _tap(Uri url) => _taps.putIfAbsent(
    "$url",
    () => TapGestureRecognizer()..onTap = () => widget.onOpenLink(url),
  );

  /// [nodes] as spans. [link] is the recognizer of the link they are in.
  List<InlineSpan> _spans(List<md.Node> nodes, [TapGestureRecognizer? link]) {
    final spans = <InlineSpan>[];
    for (final node in nodes) {
      if (node is! md.Element) {
        spans.add(
          TextSpan(
            // A line break in the source is only wrapping.
            text: node.textContent.replaceAll("\n", " "),
            // Recognizers only work on the spans that hold the text.
            recognizer: link,
            mouseCursor: link == null ? null : SystemMouseCursors.click,
          ),
        );
        continue;
      }
      final children = node.children ?? const <md.Node>[];
      final primary = Theme.of(context).colorScheme.primary;
      switch (node.tag) {
        case "br":
          spans.add(const TextSpan(text: "\n"));
        case "a":
          final url = Uri.tryParse(node.attributes["href"] ?? "");
          // Only web addresses open.
          final web =
              url != null && (url.scheme == "https" || url.scheme == "http");
          spans.add(
            TextSpan(
              style: web
                  ? TextStyle(
                      color: primary,
                      decoration: TextDecoration.underline,
                      decorationColor: primary,
                    )
                  : null,
              children: _spans(children, web ? _tap(url) : link),
            ),
          );
        case "img":
          spans.add(TextSpan(text: node.attributes["alt"]));
        default:
          spans.add(
            TextSpan(
              style: switch (node.tag) {
                "strong" => const TextStyle(fontWeight: FontWeight.bold),
                "em" => const TextStyle(fontStyle: FontStyle.italic),
                "del" => const TextStyle(
                  decoration: TextDecoration.lineThrough,
                ),
                "code" => _code,
                _ => null,
              },
              children: _spans(children, link),
            ),
          );
      }
    }
    return spans;
  }

  TextStyle get _code => TextStyle(
    fontFamily: "monospace",
    fontFamilyFallback: const ["Menlo", "Consolas", "Courier New"],
    backgroundColor: Theme.of(context).colorScheme.surfaceContainerHighest,
  );

  static const _blockTags = {
    "p",
    "ul",
    "ol",
    "li",
    "pre",
    "blockquote",
    "hr",
    "table",
    "h1",
    "h2",
    "h3",
    "h4",
    "h5",
    "h6",
  };

  static bool _isBlock(md.Node node) =>
      node is md.Element && _blockTags.contains(node.tag);

  /// [nodes] as blocks, one below the other, [gap] apart. Text and inline
  /// elements next to each other, as a tight list item has them, make one
  /// paragraph.
  Widget _blocks(List<md.Node> nodes, {double gap = 8}) {
    final blocks = <Widget>[];
    final inline = <md.Node>[];
    void endParagraph() {
      if (inline.isEmpty) return;
      blocks.add(_text(_spans(inline)));
      inline.clear();
    }

    for (final node in nodes) {
      if (_isBlock(node)) {
        endParagraph();
        blocks.add(_block(node as md.Element));
      } else {
        inline.add(node);
      }
    }
    endParagraph();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: gap,
      children: blocks,
    );
  }

  Widget _block(md.Element element) {
    final theme = Theme.of(context);
    final children = element.children ?? const <md.Node>[];
    switch (element.tag) {
      case "ul" || "ol":
        final first = int.tryParse(element.attributes["start"] ?? "") ?? 1;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 4,
          children: [
            for (final (i, item) in children.indexed)
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ConstrainedBox(
                    constraints: const BoxConstraints(minWidth: 20),
                    child: Padding(
                      padding: const EdgeInsets.only(right: 4),
                      // Left out of what is copied, where it would stand
                      // apart from its item.
                      child: SelectionContainer.disabled(
                        child: Text(
                          element.tag == "ol" ? "${first + i}." : "•",
                        ),
                      ),
                    ),
                  ),
                  Expanded(
                    child: _blocks(
                      item is md.Element ? item.children ?? const [] : [item],
                      gap: 4,
                    ),
                  ),
                ],
              ),
          ],
        );
      case "blockquote":
        return Container(
          padding: const EdgeInsets.only(left: 12),
          decoration: BoxDecoration(
            border: Border(
              left: BorderSide(color: theme.dividerColor, width: 3),
            ),
          ),
          child: _blocks(children),
        );
      case "pre":
        return _text([
          TextSpan(text: element.textContent.trimRight(), style: _code),
        ]);
      case "hr":
        return const Divider();
      case "table":
        return _table(element);
      case "h1" || "h2" || "h3" || "h4" || "h5" || "h6":
        return _text(_spans(children), style: theme.textTheme.titleSmall);
      default:
        return _blocks(children);
    }
  }

  static List<md.Element> _elements(md.Element element) => [
    ...?element.children?.whereType<md.Element>(),
  ];

  /// A table: its head in bold over its rows.
  Widget _table(md.Element table) {
    final rows = [
      for (final part in _elements(table))
        for (final row in _elements(part)) _elements(row),
    ];
    final columns = rows.fold(0, (most, row) => max(most, row.length));
    if (columns == 0) return const SizedBox.shrink();
    return Table(
      border: TableBorder.all(color: Theme.of(context).dividerColor),
      children: [
        for (final row in rows)
          TableRow(
            children: [
              for (var i = 0; i < columns; i++)
                Padding(
                  padding: const EdgeInsets.all(4),
                  child: i < row.length
                      ? Text.rich(
                          TextSpan(
                            style: row[i].tag == "th"
                                ? const TextStyle(fontWeight: FontWeight.bold)
                                : null,
                            children: _spans(row[i].children ?? const []),
                          ),
                        )
                      : const SizedBox.shrink(),
                ),
            ],
          ),
      ],
    );
  }

  /// A block of text. What is copied from it ends its line.
  Widget _text(List<InlineSpan> spans, {TextStyle? style}) => _CopiedLine(
    child: Text.rich(TextSpan(children: spans), style: style),
  );

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final several = widget.releases.length > 1;
    return SelectionArea(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 24,
        children: [
          for (final (i, release) in widget.releases.indexed)
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 12,
              children: [
                if (several)
                  _text([
                    TextSpan(text: "Amped ${release.version}"),
                  ], style: theme.textTheme.titleMedium),
                _blocks(_documents[i]),
              ],
            ),
        ],
      ),
    );
  }
}

/// Ends what is copied from [child] with a line break, which a selection over
/// several texts would otherwise run together.
class _CopiedLine extends StatefulWidget {
  const _CopiedLine({required this.child});

  final Widget child;

  @override
  State<_CopiedLine> createState() => _CopiedLineState();
}

class _CopiedLineState extends State<_CopiedLine> {
  final _delegate = _LineDelegate();

  @override
  void dispose() {
    _delegate.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      SelectionContainer(delegate: _delegate, child: widget.child);
}

class _LineDelegate extends StaticSelectionContainerDelegate {
  @override
  SelectedContent? getSelectedContent() {
    final content = super.getSelectedContent();
    final length = contentLength;
    // Only when the selection reaches the end of the text.
    if (content == null ||
        getSelection()?.endOffset != length &&
            getSelection()?.startOffset != length) {
      return content;
    }
    return SelectedContent(plainText: "${content.plainText}\n");
  }
}

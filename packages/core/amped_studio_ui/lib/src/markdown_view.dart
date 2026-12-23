import "package:flutter/gestures.dart";
import "package:flutter/widgets.dart";
import "package:markdown/markdown.dart" as md;

/// How a [MarkdownView] looks. Every studio brings its own.
class MarkdownStyle {
  const MarkdownStyle({
    required this.body,
    required this.code,
    required this.link,
    required this.line,
    required this.codeBackground,
    required this.heading,
    required this.highlight,
    this.contentsLabel,
    this.fitTables = false,
  });

  /// Running text; its size is what the rest is measured from.
  final TextStyle body;

  /// Code, inline and in blocks.
  final TextStyle code;
  final TextStyle link;

  /// Rules, borders and the bar of a quotation.
  final Color line;
  final Color codeBackground;

  /// The style of a heading that is [rem] times the base size.
  final TextStyle Function(double rem) heading;

  /// Colors the lines of a code block.
  final List<InlineSpan> Function(String code) highlight;

  /// The heading of the table of contents before the first section; without
  /// one there is none.
  final String? contentsLabel;

  /// Whether a table's columns share the width of the view, for a narrow one,
  /// rather than each being as wide as its text.
  final bool fitTables;

  double get size => body.fontSize ?? 14;
}

/// A Markdown document as widgets. Links within it (`#heading`) scroll to the
/// heading; the others are told to [onLink] as written.
class MarkdownView extends StatefulWidget {
  const MarkdownView({
    required this.markdown,
    required this.style,
    required this.onLink,
    super.key,
  });

  final String markdown;
  final MarkdownStyle style;

  /// Told of a link that leaves the document.
  final ValueChanged<String> onLink;

  @override
  State<MarkdownView> createState() => _MarkdownViewState();
}

String? _id(md.Element element) =>
    element.generatedId ?? element.attributes["id"];

/// What the reference's links and headings share: the keys of the headings
/// and the recognizers of the links, which the view disposes.
class _Refs {
  _Refs(this._onLink, this._style);

  final ValueGetter<ValueChanged<String>> _onLink;
  final ValueGetter<MarkdownStyle> _style;

  MarkdownStyle get style => _style();
  final Map<String, GlobalKey> anchors = {};
  final Map<String, TapGestureRecognizer> _taps = {};

  void _scrollTo(String id) {
    final context = anchors[id]?.currentContext;
    if (context == null) return;
    Scrollable.ensureVisible(
      context,
      duration: Duration.zero,
      alignment: 0,
    );
  }

  /// The recognizer of the link to [href], made once.
  TapGestureRecognizer tap(String href) => _taps.putIfAbsent(
    href,
    () => TapGestureRecognizer()
      ..onTap = () {
        if (href.startsWith("#")) {
          _scrollTo(href.substring(1));
        } else {
          _onLink()(href);
        }
      },
  );

  void clear() {
    for (final tap in _taps.values) {
      tap.dispose();
    }
    _taps.clear();
    anchors.clear();
  }
}

class _MarkdownViewState extends State<MarkdownView> {
  late final _Refs _refs = _Refs(() => widget.onLink, () => widget.style);
  late List<md.Element> _nodes = _parse();

  @override
  void didUpdateWidget(MarkdownView old) {
    super.didUpdateWidget(old);
    if (old.markdown != widget.markdown) {
      _refs.clear();
      _nodes = _parse();
    }
  }

  @override
  void dispose() {
    _refs.clear();
    super.dispose();
  }

  List<md.Element> _parse() => [
    ...md.Document(
      extensionSet: md.ExtensionSet.gitHubWeb,
    ).parseLines(widget.markdown.split("\n")).whereType<md.Element>(),
  ];

  @override
  Widget build(BuildContext context) {
    final children = <Widget>[];
    var contentsDone = false;
    for (final node in _nodes) {
      if (!contentsDone &&
          node.tag == "h2" &&
          widget.style.contentsLabel != null) {
        contentsDone = true;
        children.add(_Contents(nodes: _nodes, refs: _refs));
      }
      children.add(_Block(node, refs: _refs, top: children.isEmpty));
    }
    return DefaultTextStyle(
      style: widget.style.body,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: children,
      ),
    );
  }
}

List<InlineSpan> _inline(
  _Refs refs,
  List<md.Node> nodes,
  TextStyle style,
) {
  final spans = <InlineSpan>[];
  for (final node in nodes) {
    if (node is md.Text) {
      // A line the source wraps is one run of text; a hard break is a `br`.
      spans.add(TextSpan(text: node.text.replaceAll("\n", " ")));
      continue;
    }
    if (node is! md.Element) continue;
    switch (node.tag) {
      case "strong":
        spans.add(
          TextSpan(
            children: _inline(refs, node.children ?? const [], style),
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
        );
      case "em":
        spans.add(
          TextSpan(
            children: _inline(refs, node.children ?? const [], style),
            style: const TextStyle(fontStyle: FontStyle.italic),
          ),
        );
      case "code":
        spans.add(
          TextSpan(
            text: _unescaped(node.textContent),
            style: refs.style.code.copyWith(
              fontSize: (style.fontSize ?? refs.style.size) * 0.92,
              color: style.color,
              fontWeight: style.fontWeight,
            ),
          ),
        );
      case "a":
        final href = node.attributes["href"] ?? "";
        spans.add(
          // A recognizer answers only for its span's own text, so the link's
          // words are one span.
          TextSpan(
            text: _unescaped(node.textContent.replaceAll("\n", " ")),
            style: refs.style.link,
            recognizer: refs.tap(href),
            mouseCursor: SystemMouseCursors.click,
          ),
        );
      case "br":
        spans.add(const TextSpan(text: "\n"));
      default:
        spans.addAll(_inline(refs, node.children ?? const [], style));
    }
  }
  return spans;
}

/// Code as the Markdown parser leaves it, HTML-escaped, as it was written.
String _unescaped(String code) => code
    .replaceAll("&lt;", "<")
    .replaceAll("&gt;", ">")
    .replaceAll("&quot;", '"')
    .replaceAll("&#39;", "'")
    .replaceAll("&amp;", "&");

/// Text made of Markdown inline nodes.
class _Rich extends StatelessWidget {
  const _Rich(this.nodes, this.style, {required this.refs});

  final List<md.Node> nodes;
  final TextStyle style;
  final _Refs refs;

  @override
  Widget build(BuildContext context) => Text.rich(
    TextSpan(children: _inline(refs, nodes, style), style: style),
  );
}

/// The table of contents.
class _Contents extends StatelessWidget {
  const _Contents({required this.nodes, required this.refs});

  final List<md.Node> nodes;
  final _Refs refs;

  @override
  Widget build(BuildContext context) {
    final sections = <(md.Element, List<md.Element>)>[];
    for (final node in nodes) {
      if (node is! md.Element) continue;
      if (node.tag == "h2" || (node.tag == "h3" && sections.isEmpty)) {
        sections.add((node, []));
      } else if (node.tag == "h3") {
        sections.last.$2.add(node);
      }
    }
    return Container(
      margin: const EdgeInsets.only(top: 24),
      padding: const EdgeInsets.fromLTRB(18, 4, 18, 8),
      decoration: BoxDecoration(
        border: Border.all(color: refs.style.line),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 12, bottom: 8),
            child: Text(
              refs.style.contentsLabel!,
              style: refs.style.heading(1.2),
            ),
          ),
          LayoutBuilder(
            builder: (context, box) {
              if (box.maxWidth < 460 || sections.length < 2) {
                return _ContentsColumn(sections, refs: refs);
              }
              // Two columns, as the sections fall.
              var total = 0;
              for (final (_, under) in sections) {
                total += 1 + under.length;
              }
              var count = 0;
              var split = sections.length;
              for (final (i, (_, under)) in sections.indexed) {
                count += 1 + under.length;
                if (count >= total / 2) {
                  split = i + 1;
                  break;
                }
              }
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: _ContentsColumn(
                      sections.sublist(0, split),
                      refs: refs,
                    ),
                  ),
                  const SizedBox(width: 20),
                  Expanded(
                    child: _ContentsColumn(
                      sections.sublist(split),
                      refs: refs,
                    ),
                  ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}

class _ContentsColumn extends StatelessWidget {
  const _ContentsColumn(this.sections, {required this.refs});

  final List<(md.Element, List<md.Element>)> sections;
  final _Refs refs;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      for (final (heading, under) in sections) ...[
        _ContentsEntry(heading, sub: false, refs: refs),
        for (final sub in under) _ContentsEntry(sub, sub: true, refs: refs),
      ],
    ],
  );
}

class _ContentsEntry extends StatelessWidget {
  const _ContentsEntry(this.heading, {required this.sub, required this.refs});

  final md.Element heading;
  final bool sub;
  final _Refs refs;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.only(left: sub ? 20 : 0, bottom: 1),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 14,
          child: Text(
            sub ? "◦" : "•",
            style: refs.style.body.copyWith(height: 1.7),
          ),
        ),
        Expanded(
          child: Text.rich(
            TextSpan(
              text: heading.textContent,
              recognizer: refs.tap("#${_id(heading)}"),
              style: refs.style.link,
            ),
            style: refs.style.body.copyWith(height: 1.7),
          ),
        ),
      ],
    ),
  );
}

/// One block of the reference: a heading, paragraph, code, list or table.
class _Block extends StatelessWidget {
  const _Block(this.element, {required this.refs, this.top = false});

  final md.Element element;
  final _Refs refs;
  final bool top;

  @override
  Widget build(BuildContext context) {
    switch (element.tag) {
      case "h1":
        return Padding(
          padding: EdgeInsets.only(top: top ? 0 : 16, right: 90),
          child: _Heading(
            element,
            1.35,
            spacing: -0.02 * 1.35 * 16,
            refs: refs,
          ),
        );
      case "h2":
        return Padding(
          padding: const EdgeInsets.only(top: 32, bottom: 4),
          child: _Heading(element, 1.2, refs: refs),
        );
      case "h3":
        return Padding(
          padding: const EdgeInsets.only(top: 18, bottom: 2),
          child: _Heading(element, 1.17, refs: refs),
        );
      case "h4":
      case "h5":
      case "h6":
        return Padding(
          padding: const EdgeInsets.only(top: 14),
          child: _Heading(element, 1, refs: refs),
        );
      case "p":
        return Padding(
          padding: const EdgeInsets.only(top: 14),
          child: _Rich(
            element.children ?? const [],
            refs.style.body,
            refs: refs,
          ),
        );
      case "pre":
        return Padding(
          padding: const EdgeInsets.only(top: 14),
          child: _CodeBlock(_unescaped(element.textContent), refs: refs),
        );
      case "ul":
      case "ol":
        return Padding(
          padding: const EdgeInsets.only(top: 14),
          child: _ListBlock(element, 0, refs: refs),
        );
      case "table":
        return Padding(
          padding: const EdgeInsets.only(top: 14),
          child: _TableBlock(element, refs: refs),
        );
      case "blockquote":
        return Padding(
          padding: const EdgeInsets.only(top: 14),
          child: Container(
            padding: const EdgeInsets.only(left: 14),
            decoration: BoxDecoration(
              border: Border(
                left: BorderSide(color: refs.style.line, width: 3),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final child in element.children ?? const <md.Node>[])
                  if (child is md.Element) _Block(child, refs: refs),
              ],
            ),
          ),
        );
      case "hr":
        return Padding(
          padding: const EdgeInsets.only(top: 14),
          child: SizedBox(
            height: 1,
            child: ColoredBox(color: refs.style.line),
          ),
        );
      default:
        return Padding(
          padding: const EdgeInsets.only(top: 14),
          child: _Rich(
            element.children ?? const [],
            refs.style.body,
            refs: refs,
          ),
        );
    }
  }
}

class _Heading extends StatelessWidget {
  const _Heading(
    this.element,
    this.rem, {
    required this.refs,
    this.spacing = 0,
  });

  final md.Element element;
  final double rem;
  final double spacing;
  final _Refs refs;

  @override
  Widget build(BuildContext context) => KeyedSubtree(
    key: refs.anchors.putIfAbsent(_id(element) ?? "", GlobalKey.new),
    child: _Rich(
      element.children ?? const [],
      refs.style.heading(rem).copyWith(letterSpacing: spacing),
      refs: refs,
    ),
  );
}

/// A block of code, colored by [MarkdownStyle.highlight].
class _CodeBlock extends StatelessWidget {
  const _CodeBlock(this.source, {required this.refs});

  final String source;
  final _Refs refs;

  @override
  Widget build(BuildContext context) {
    final code = source.endsWith("\n")
        ? source.substring(0, source.length - 1)
        : source;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: refs.style.codeBackground,
        borderRadius: BorderRadius.circular(10),
      ),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Text.rich(
          TextSpan(
            children: refs.style.highlight(code),
            style: refs.style.code.copyWith(fontSize: refs.style.size * 0.84),
          ),
          softWrap: false,
        ),
      ),
    );
  }
}

class _ListBlock extends StatelessWidget {
  const _ListBlock(this.list, this.depth, {required this.refs});

  final md.Element list;
  final int depth;
  final _Refs refs;

  @override
  Widget build(BuildContext context) {
    final ordered = list.tag == "ol";
    final start = int.tryParse(list.attributes["start"] ?? "") ?? 1;
    final items = [
      for (final child in list.children ?? const <md.Node>[])
        if (child is md.Element && child.tag == "li") child,
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (i, item) in items.indexed)
          Padding(
            padding: EdgeInsets.only(top: i == 0 ? 0 : 4),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: ordered ? 26 : 22,
                  child: Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: Text(
                      ordered ? "${start + i}." : (depth == 0 ? "•" : "◦"),
                      textAlign: TextAlign.right,
                      style: refs.style.body,
                    ),
                  ),
                ),
                Expanded(child: _ItemBlock(item, depth, refs: refs)),
              ],
            ),
          ),
      ],
    );
  }
}

class _ItemBlock extends StatelessWidget {
  const _ItemBlock(this.item, this.depth, {required this.refs});

  final md.Element item;
  final int depth;
  final _Refs refs;

  @override
  Widget build(BuildContext context) {
    final parts = <Widget>[];
    var run = <md.Node>[];
    void flush() {
      if (run.isEmpty) return;
      parts.add(_Rich(run, refs.style.body, refs: refs));
      run = [];
    }

    for (final child in item.children ?? const <md.Node>[]) {
      if (child is md.Element &&
          const {"p", "ul", "ol", "pre", "table", "blockquote"}.contains(
            child.tag,
          )) {
        flush();
        parts.add(
          switch (child.tag) {
            "p" => _Rich(
              child.children ?? const [],
              refs.style.body,
              refs: refs,
            ),
            "ul" || "ol" => _ListBlock(child, depth + 1, refs: refs),
            "pre" => _CodeBlock(_unescaped(child.textContent), refs: refs),
            "table" => _TableBlock(child, refs: refs),
            _ => _Block(child, refs: refs),
          },
        );
      } else {
        run.add(child);
      }
    }
    flush();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (i, part) in parts.indexed)
          Padding(
            padding: EdgeInsets.only(top: i == 0 ? 0 : 6),
            child: part,
          ),
      ],
    );
  }
}

class _TableBlock extends StatelessWidget {
  const _TableBlock(this.table, {required this.refs});

  final md.Element table;
  final _Refs refs;

  @override
  Widget build(BuildContext context) {
    final rows = <TableRow>[];
    var columns = 0;
    void gather(md.Element? section, {required bool head}) {
      if (section == null) return;
      for (final row in section.children ?? const <md.Node>[]) {
        if (row is! md.Element || row.tag != "tr") continue;
        final cells = [
          for (final cell in row.children ?? const <md.Node>[])
            if (cell is md.Element) cell,
        ];
        columns = columns < cells.length ? cells.length : columns;
        rows.add(
          TableRow(
            children: [
              for (final cell in cells)
                Padding(
                  padding: const EdgeInsets.symmetric(
                    vertical: 5,
                    horizontal: 10,
                  ),
                  child: _Rich(
                    cell.children ?? const [],
                    head || cell.tag == "th"
                        ? refs.style.body.copyWith(fontWeight: FontWeight.w700)
                        : refs.style.body,
                    refs: refs,
                  ),
                ),
            ],
          ),
        );
      }
    }

    for (final child in table.children ?? const <md.Node>[]) {
      if (child is! md.Element) continue;
      gather(child, head: child.tag == "thead");
    }
    // Rows are as long as the longest.
    for (final (i, row) in rows.indexed) {
      if (row.children.length < columns) {
        rows[i] = TableRow(
          children: [
            ...row.children,
            for (var c = row.children.length; c < columns; c++)
              const SizedBox.shrink(),
          ],
        );
      }
    }
    if (rows.isEmpty) return const SizedBox.shrink();
    return Table(
      border: TableBorder.all(color: refs.style.line),
      defaultColumnWidth: refs.style.fitTables
          ? const FlexColumnWidth()
          : const IntrinsicColumnWidth(),
      defaultVerticalAlignment: TableCellVerticalAlignment.top,
      children: rows,
    );
  }
}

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

  /// Whether a table's columns share the width of the view, for a narrow one,
  /// rather than each being as wide as its text.
  final bool fitTables;

  double get size => body.fontSize ?? 14;
}

/// A Markdown document as widgets. Links within it (`#heading`) scroll to the
/// heading; the others, and those to a heading it has not got, are told to
/// [onLink] as written.
class MarkdownView extends StatefulWidget {
  const MarkdownView({
    required this.markdown,
    required this.style,
    required this.onLink,
    this.anchor,
    this.terms = const {},
    this.onTerm,
    this.onTermHover,
    super.key,
  });

  /// The heading to be at once shown, by its id.
  final String? anchor;

  /// Names that, written as inline code, can be tapped and hovered.
  final Set<String> terms;
  final ValueChanged<String>? onTerm;

  /// Told of the name the pointer came over and where, and of null once it
  /// left.
  final void Function(String? term, Offset at)? onTermHover;

  final String markdown;
  final MarkdownStyle style;

  /// Told of a link that leaves the document.
  final ValueChanged<String> onLink;

  @override
  State<MarkdownView> createState() => _MarkdownViewState();
}

String? _id(md.Element element) =>
    element.generatedId ?? element.attributes["id"];

/// The anchor of the table row that defines [term].
String termAnchor(String term) => "term:$term";

/// The names [cell] defines: those written as code in it. A function's is the
/// part before its parentheses.
List<String> definedTerms(md.Element cell) => [
  for (final node in cell.children ?? const <md.Node>[])
    if (node is md.Element && node.tag == "code")
      for (final word
          in node.textContent.contains("(")
              ? [node.textContent.split("(").first]
              : node.textContent.split(" "))
        if (_name.hasMatch(word)) word,
];

final RegExp _name = RegExp(r"^[a-z_][a-z0-9_]*$");

/// What the reference's links and headings share: the keys of the headings
/// and the recognizers of the links, which the view disposes.
class _Refs {
  _Refs(this._onLink, this._style, this._view);

  final ValueGetter<MarkdownView> _view;
  Set<String> get terms => _view().terms;
  ValueChanged<String>? get onTerm => _view().onTerm;
  void Function(String? term, Offset at)? get onTermHover =>
      _view().onTermHover;

  /// The row each term's anchor is at: the first that defines it.
  final Map<String, md.Element> termRows = {};

  final ValueGetter<ValueChanged<String>> _onLink;
  final ValueGetter<MarkdownStyle> _style;

  MarkdownStyle get style => _style();
  final Map<String, GlobalKey> anchors = {};
  final Map<String, TapGestureRecognizer> _taps = {};

  void _follow(String href) {
    if (href.startsWith("#") && scrollTo(href.substring(1))) return;
    _onLink()(href);
  }

  bool scrollTo(String id) {
    final context = anchors[id]?.currentContext;
    if (context == null) return false;
    Scrollable.ensureVisible(
      context,
      duration: Duration.zero,
      alignment: 0,
    );
    return true;
  }

  /// The recognizer of the link to [href], made once.
  TapGestureRecognizer tap(String href) => _taps.putIfAbsent(
    href,
    () => TapGestureRecognizer()
      ..onTap = () {
        _follow(href);
      },
  );

  /// The recognizer of [term], made once.
  TapGestureRecognizer tapTerm(String term) => _taps.putIfAbsent(
    termAnchor(term),
    () => TapGestureRecognizer()..onTap = () => onTerm?.call(term),
  );

  void clear() {
    termRows.clear();
    for (final tap in _taps.values) {
      tap.dispose();
    }
    _taps.clear();
    anchors.clear();
  }
}

class _MarkdownViewState extends State<MarkdownView> {
  late final _Refs _refs = _Refs(
    () => widget.onLink,
    () => widget.style,
    () => widget,
  );
  late List<md.Element> _nodes = _parse();

  @override
  void initState() {
    super.initState();
    if (widget.anchor case final anchor?) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _refs.scrollTo(anchor);
      });
    }
  }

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
      // The text is drawn, not put in a page: it stays as it was written.
      encodeHtml: false,
    ).parseLines(widget.markdown.split("\n")).whereType<md.Element>(),
  ];

  @override
  Widget build(BuildContext context) {
    final children = <Widget>[];
    for (final node in _nodes) {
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
      case "code"
          when refs.onTerm != null && refs.terms.contains(node.textContent):
        final term = node.textContent;
        spans.add(
          // The recognizer and the hover answer for the span's own text.
          TextSpan(
            text: term,
            style: refs.style.code.copyWith(
              fontSize: (style.fontSize ?? refs.style.size) * 0.92,
              color: refs.style.link.color,
              fontWeight: style.fontWeight,
            ),
            recognizer: refs.tapTerm(term),
            mouseCursor: SystemMouseCursors.click,
            onEnter: (event) => refs.onTermHover?.call(term, event.position),
            onExit: (event) => refs.onTermHover?.call(null, event.position),
          ),
        );
      case "code":
        spans.add(
          TextSpan(
            children: refs.style.highlight(node.textContent),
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
            text: node.textContent.replaceAll("\n", " "),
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
          child: _CodeBlock(element.textContent, refs: refs),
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
            "pre" => _CodeBlock(child.textContent, refs: refs),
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

/// A table cell that the anchors of the [terms] it defines are on.
class _Anchored extends StatelessWidget {
  const _Anchored(this.terms, {required this.refs, required this.child});

  final List<String> terms;
  final _Refs refs;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    var anchored = child;
    for (final term in terms) {
      anchored = KeyedSubtree(
        key: refs.anchors.putIfAbsent(termAnchor(term), GlobalKey.new),
        child: anchored,
      );
    }
    return anchored;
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
        final terms = head || cells.isEmpty
            ? const <String>[]
            : [
                for (final term in definedTerms(cells.first))
                  if (identical(
                    refs.termRows.putIfAbsent(term, () => row),
                    row,
                  ))
                    term,
              ];
        columns = columns < cells.length ? cells.length : columns;
        rows.add(
          TableRow(
            children: [
              for (final (i, cell) in cells.indexed)
                _Anchored(
                  i == 0 ? terms : const [],
                  refs: refs,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      vertical: 5,
                      horizontal: 10,
                    ),
                    child: _Rich(
                      cell.children ?? const [],
                      head || cell.tag == "th"
                          ? refs.style.body.copyWith(
                              fontWeight: FontWeight.w700,
                            )
                          : refs.style.body,
                      refs: refs,
                    ),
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

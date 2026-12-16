import "package:amped_preset/amped_preset.dart";
import "package:flutter/gestures.dart";
import "package:flutter/widgets.dart";
import "package:markdown/markdown.dart" as md;

import "../theme/colors.dart";
import "../theme/text.dart";

/// Where the reference's links to other files go: the repository.
final Uri referenceBase = Uri.parse(
  "https://github.com/hanskokx/amped/tree/main/packages/amped_preset/doc/",
);

/// The language reference: the Markdown of the file the engine is
/// documented in, as widgets, with a table of contents before its first
/// section.
class ReferenceView extends StatefulWidget {
  const ReferenceView({
    required this.markdown,
    required this.onLink,
    super.key,
  });

  final String markdown;

  /// Told of a link that leaves the reference.
  final ValueChanged<Uri> onLink;

  @override
  State<ReferenceView> createState() => _ReferenceViewState();
}

const double _size = 0.93 * 16;

TextStyle get _body => AmpedText.base.copyWith(fontSize: _size);

const _link = TextStyle(
  color: AmpedColors.accentSoft,
  decoration: TextDecoration.underline,
  decorationColor: AmpedColors.accentSoft,
);

String? _id(md.Element element) =>
    element.generatedId ?? element.attributes["id"];

/// What the reference's links and headings share: the keys of the headings
/// and the recognizers of the links, which the view disposes.
class _Refs {
  _Refs(this._onLink);

  final ValueGetter<ValueChanged<Uri>> _onLink;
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
          _onLink()(referenceBase.resolve(href));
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

class _ReferenceViewState extends State<ReferenceView> {
  late final _Refs _refs = _Refs(() => widget.onLink);
  late List<md.Element> _nodes = _parse();

  @override
  void didUpdateWidget(ReferenceView old) {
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
      if (!contentsDone && node.tag == "h2") {
        contentsDone = true;
        children.add(_Contents(nodes: _nodes, refs: _refs));
      }
      children.add(_Block(node, refs: _refs, top: children.isEmpty));
    }
    return DefaultTextStyle(
      style: _body,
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
      spans.add(TextSpan(text: node.text));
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
            style: AmpedText.code(
              size: (style.fontSize ?? _size) * 0.92,
              color: style.color ?? AmpedColors.text,
            ).copyWith(fontWeight: style.fontWeight),
          ),
        );
      case "a":
        final href = node.attributes["href"] ?? "";
        spans.add(
          TextSpan(
            children: _inline(refs, node.children ?? const [], style),
            style: _link,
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
        border: Border.all(color: AmpedColors.line),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 12, bottom: 8),
            child: Text(
              "Contents",
              style: AmpedText.rem(1.2, weight: FontWeight.w700, height: 1.2),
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
            style: AmpedText.base.copyWith(fontSize: _size, height: 1.7),
          ),
        ),
        Expanded(
          child: Text.rich(
            TextSpan(
              text: heading.textContent,
              recognizer: refs.tap("#${_id(heading)}"),
              style: _link,
            ),
            style: AmpedText.base.copyWith(fontSize: _size, height: 1.7),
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
          child: _Rich(element.children ?? const [], _body, refs: refs),
        );
      case "pre":
        return Padding(
          padding: const EdgeInsets.only(top: 14),
          child: _CodeBlock(_unescaped(element.textContent)),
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
            decoration: const BoxDecoration(
              border: Border(
                left: BorderSide(color: AmpedColors.controlLine, width: 3),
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
        return const Padding(
          padding: EdgeInsets.only(top: 14),
          child: SizedBox(
            height: 1,
            child: ColoredBox(color: AmpedColors.line),
          ),
        );
      default:
        return Padding(
          padding: const EdgeInsets.only(top: 14),
          child: _Rich(element.children ?? const [], _body, refs: refs),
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
      AmpedText.rem(
        rem,
        weight: FontWeight.w700,
        height: 1.2,
      ).copyWith(letterSpacing: spacing),
      refs: refs,
    ),
  );
}

/// Code, with the preset language's colors.
class _CodeBlock extends StatelessWidget {
  const _CodeBlock(this.source);

  final String source;

  @override
  Widget build(BuildContext context) {
    final code = source.endsWith("\n")
        ? source.substring(0, source.length - 1)
        : source;
    final style = AmpedText.code(size: 12.5, lineHeight: 12.5 * 1.55);
    final spans = <InlineSpan>[];
    var at = 0;
    for (final span in highlightPreset(code)) {
      if (span.start > at) {
        spans.add(TextSpan(text: code.substring(at, span.start)));
      }
      spans.add(
        TextSpan(
          text: code.substring(span.start, span.end),
          style: TextStyle(color: AmpedColors.syntax[span.kind.name]),
        ),
      );
      at = span.end;
    }
    if (at < code.length) spans.add(TextSpan(text: code.substring(at)));
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AmpedColors.code,
        borderRadius: BorderRadius.circular(10),
      ),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Text.rich(
          TextSpan(children: spans, style: style),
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
                      style: _body,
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
      parts.add(_Rich(run, _body, refs: refs));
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
            "p" => _Rich(child.children ?? const [], _body, refs: refs),
            "ul" || "ol" => _ListBlock(child, depth + 1, refs: refs),
            "pre" => _CodeBlock(_unescaped(child.textContent)),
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
                        ? _body.copyWith(fontWeight: FontWeight.w700)
                        : _body,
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
      border: TableBorder.all(color: AmpedColors.line),
      defaultColumnWidth: const IntrinsicColumnWidth(),
      defaultVerticalAlignment: TableCellVerticalAlignment.top,
      children: rows,
    );
  }
}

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

class _ReferenceViewState extends State<ReferenceView> {
  static const double _size = 0.93 * 16;

  final Map<String, GlobalKey> _anchors = {};
  final List<TapGestureRecognizer> _taps = [];
  late List<Widget> _blocks;

  @override
  void initState() {
    super.initState();
    _blocks = _build();
  }

  @override
  void didUpdateWidget(ReferenceView old) {
    super.didUpdateWidget(old);
    if (old.markdown != widget.markdown) {
      _clear();
      _blocks = _build();
    }
  }

  void _clear() {
    for (final tap in _taps) {
      tap.dispose();
    }
    _taps.clear();
    _anchors.clear();
  }

  @override
  void dispose() {
    _clear();
    super.dispose();
  }

  List<Widget> _build() {
    final nodes = md.Document(
      extensionSet: md.ExtensionSet.gitHubWeb,
    ).parseLines(widget.markdown.split("\n"));
    final result = <Widget>[];
    var contentsDone = false;
    for (final node in nodes) {
      if (node is! md.Element) continue;
      if (!contentsDone && node.tag == "h2") {
        contentsDone = true;
        result.add(_contents(nodes));
      }
      result.add(_block(node, top: result.isEmpty));
    }
    return result;
  }

  String? _id(md.Element element) =>
      element.generatedId ?? element.attributes["id"];

  void _scrollTo(String id) {
    final context = _anchors[id]?.currentContext;
    if (context == null) return;
    Scrollable.ensureVisible(
      context,
      duration: Duration.zero,
      alignment: 0,
    );
  }

  TapGestureRecognizer _tap(String href) {
    final tap = TapGestureRecognizer()
      ..onTap = () {
        if (href.startsWith("#")) {
          _scrollTo(href.substring(1));
        } else {
          widget.onLink(referenceBase.resolve(href));
        }
      };
    _taps.add(tap);
    return tap;
  }

  // The table of contents.

  Widget _contents(List<md.Node> nodes) {
    final sections = <(md.Element, List<md.Element>)>[];
    for (final node in nodes) {
      if (node is! md.Element) continue;
      if (node.tag == "h2" || (node.tag == "h3" && sections.isEmpty)) {
        sections.add((node, []));
      } else if (node.tag == "h3") {
        sections.last.$2.add(node);
      }
    }
    Widget entry(md.Element heading, {required bool sub}) => Padding(
      padding: EdgeInsets.only(left: sub ? 20 : 0, bottom: 1),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 14,
            child: Text(
              sub ? "◦" : "•",
              style: AmpedText.base.copyWith(
                fontSize: _size,
                height: 1.7,
              ),
            ),
          ),
          Expanded(
            child: Text.rich(
              TextSpan(
                text: heading.textContent,
                recognizer: _tap("#${_id(heading)}"),
                style: _link,
              ),
              style: AmpedText.base.copyWith(fontSize: _size, height: 1.7),
            ),
          ),
        ],
      ),
    );
    Widget column(List<(md.Element, List<md.Element>)> some) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (heading, under) in some) ...[
          entry(heading, sub: false),
          for (final sub in under) entry(sub, sub: true),
        ],
      ],
    );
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
                return column(sections);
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
                  Expanded(child: column(sections.sublist(0, split))),
                  const SizedBox(width: 20),
                  Expanded(child: column(sections.sublist(split))),
                ],
              );
            },
          ),
        ],
      ),
    );
  }

  // Blocks.

  TextStyle get _body => AmpedText.base.copyWith(fontSize: _size);

  TextStyle get _link => const TextStyle(
    color: AmpedColors.accentSoft,
    decoration: TextDecoration.underline,
    decorationColor: AmpedColors.accentSoft,
  );

  Widget _block(md.Element element, {bool top = false}) {
    switch (element.tag) {
      case "h1":
        return Padding(
          padding: EdgeInsets.only(top: top ? 0 : 16, right: 90),
          child: _heading(element, 1.35, spacing: -0.02 * 1.35 * 16),
        );
      case "h2":
        return Padding(
          padding: const EdgeInsets.only(top: 32, bottom: 4),
          child: _heading(element, 1.2),
        );
      case "h3":
        return Padding(
          padding: const EdgeInsets.only(top: 18, bottom: 2),
          child: _heading(element, 1.17),
        );
      case "h4":
      case "h5":
      case "h6":
        return Padding(
          padding: const EdgeInsets.only(top: 14),
          child: _heading(element, 1),
        );
      case "p":
        return Padding(
          padding: const EdgeInsets.only(top: 14),
          child: _text(element.children ?? const [], _body),
        );
      case "pre":
        return Padding(
          padding: const EdgeInsets.only(top: 14),
          child: _code(_unescaped(element.textContent)),
        );
      case "ul":
      case "ol":
        return Padding(
          padding: const EdgeInsets.only(top: 14),
          child: _list(element, 0),
        );
      case "table":
        return Padding(
          padding: const EdgeInsets.only(top: 14),
          child: _table(element),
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
                  if (child is md.Element) _block(child),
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
          child: _text(element.children ?? const [], _body),
        );
    }
  }

  Widget _heading(md.Element element, double rem, {double spacing = 0}) {
    final key = _anchors.putIfAbsent(_id(element) ?? "", GlobalKey.new);
    return KeyedSubtree(
      key: key,
      child: _text(
        element.children ?? const [],
        AmpedText.rem(
          rem,
          weight: FontWeight.w700,
          height: 1.2,
        ).copyWith(letterSpacing: spacing),
      ),
    );
  }

  Widget _text(List<md.Node> nodes, TextStyle style) => Text.rich(
    TextSpan(children: _inline(nodes, style), style: style),
  );

  List<InlineSpan> _inline(List<md.Node> nodes, TextStyle style) {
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
              children: _inline(node.children ?? const [], style),
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
          );
        case "em":
          spans.add(
            TextSpan(
              children: _inline(node.children ?? const [], style),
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
              children: _inline(node.children ?? const [], style),
              style: _link,
              recognizer: _tap(href),
              mouseCursor: SystemMouseCursors.click,
            ),
          );
        case "br":
          spans.add(const TextSpan(text: "\n"));
        default:
          spans.addAll(_inline(node.children ?? const [], style));
      }
    }
    return spans;
  }

  /// Code as the Markdown parser leaves it, HTML-escaped, as it was written.
  static String _unescaped(String code) => code
      .replaceAll("&lt;", "<")
      .replaceAll("&gt;", ">")
      .replaceAll("&quot;", '"')
      .replaceAll("&#39;", "'")
      .replaceAll("&amp;", "&");

  Widget _code(String source) {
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

  Widget _list(md.Element list, int depth) {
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
                Expanded(child: _item(item, depth)),
              ],
            ),
          ),
      ],
    );
  }

  Widget _item(md.Element item, int depth) {
    final parts = <Widget>[];
    var run = <md.Node>[];
    void flush() {
      if (run.isEmpty) return;
      parts.add(_text(run, _body));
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
            "p" => _text(child.children ?? const [], _body),
            "ul" || "ol" => _list(child, depth + 1),
            "pre" => _code(_unescaped(child.textContent)),
            "table" => _table(child),
            _ => _block(child),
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

  Widget _table(md.Element table) {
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
                  child: _text(
                    cell.children ?? const [],
                    head || cell.tag == "th"
                        ? _body.copyWith(fontWeight: FontWeight.w700)
                        : _body,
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

  @override
  Widget build(BuildContext context) {
    return DefaultTextStyle(
      style: _body,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: _blocks,
      ),
    );
  }
}

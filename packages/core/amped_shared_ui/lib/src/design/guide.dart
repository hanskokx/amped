import "package:amped_theme/amped_theme.dart";
import "package:flutter/foundation.dart";
import "package:flutter/widgets.dart";
import "package:markdown/markdown.dart" as md;

import "buttons.dart";
import "fields.dart";
import "markdown_view.dart";
import "panel_header.dart";
import "pressable.dart";
import "tab_bar.dart";

/// One article of a [StudioGuide].
class GuideTopic {
  const GuideTopic({
    required this.id,
    required this.title,
    required this.markdown,
    this.note,
    this.article,
  });

  /// What a link to the topic says.
  final String id;
  final String title;

  /// The article, which the search reads too.
  final String markdown;

  /// A second line under the title in the list, for what is searched for.
  final String? Function(String query)? note;

  /// The article as something else than [markdown] alone, such as with
  /// pictures in it.
  final Widget Function(
    BuildContext context,
    MarkdownStyle style,
    ValueChanged<String> onLink,
  )?
  article;
}

/// The topics under one tab of a [StudioGuide].
class GuideSection {
  const GuideSection({
    required this.label,
    required this.allLabel,
    required this.topics,
  });

  /// On the tab.
  final String label;

  /// On the button that goes from an article back to the list.
  final String allLabel;
  final List<GuideTopic> topics;
}

/// Where a name is defined: a row of a table in a topic.
class GuideTerm {
  const GuideTerm({
    required this.section,
    required this.topic,
    required this.entry,
  });

  final int section;
  final String topic;

  /// What the row says, the name first.
  final String entry;
}

/// The names the tables of [topics] define, each with every row that does:
/// those whose first cell has it as code.
Map<String, List<GuideTerm>> guideTerms(
  List<GuideTopic> topics, {
  int section = 0,
}) {
  final terms = <String, List<GuideTerm>>{};
  Iterable<md.Element> under(md.Node node, String tag) sync* {
    if (node is! md.Element) return;
    if (node.tag == tag) {
      yield node;
      return;
    }
    for (final child in node.children ?? const <md.Node>[]) {
      yield* under(child, tag);
    }
  }

  for (final topic in topics) {
    final nodes = md.Document(
      extensionSet: md.ExtensionSet.gitHubWeb,
      encodeHtml: false,
    ).parseLines(topic.markdown.split("\n"));
    final rows = nodes
        .expand((node) => under(node, "tbody"))
        .expand((body) => under(body, "tr"));
    for (final row in rows) {
      final cells = row.children?.whereType<md.Element>().toList() ?? const [];
      if (cells.isEmpty) continue;
      final entry = cells
          .map((cell) => cell.textContent)
          .where((text) => text.isNotEmpty)
          .join(" · ");
      for (final term in definedTerms(cells.first)) {
        (terms[term] ??= []).add(
          GuideTerm(section: section, topic: topic.id, entry: entry),
        );
      }
    }
  }
  return terms;
}

/// The reference a studio shows while its user works: topics to pick from,
/// searched by what they say, and the article of the one picked.
/// A topic to show. Each new one is shown, even when it names the same topic
/// as the last.
class GuideRequest {
  GuideRequest(this.topic, {this.section = 0});

  final String topic;
  final int section;
}

class StudioGuide extends StatefulWidget {
  const StudioGuide({
    required this.title,
    required this.sections,
    required this.searchLabel,
    required this.noMatches,
    required this.highlight,
    required this.onLink,
    this.actions = const [],
    this.linkTerms = false,
    this.request,
    super.key,
  });

  /// The topic asked for, shown when it is new.
  final GuideRequest? request;

  /// Whether the names the tables define are links to their rows, with the
  /// row shown under the pointer, wherever they are written as code.
  final bool linkTerms;

  final String title;

  /// One section shows no tabs.
  final List<GuideSection> sections;
  final String searchLabel;
  final String noMatches;

  /// Colors the lines of a code block.
  final List<InlineSpan> Function(String code) highlight;

  /// Told of a link that leads to no topic.
  final ValueChanged<String> onLink;

  /// Beside the title.
  final List<Widget> actions;

  @override
  State<StudioGuide> createState() => _StudioGuideState();
}

/// A heading's id, as the Markdown parser makes it.
String _slug(String heading) => heading
    .toLowerCase()
    .replaceAll(RegExp(r"[^a-z0-9 _-]"), "")
    .trim()
    .replaceAll(" ", "-");

final RegExp _headings = RegExp(r"^#{1,6}\s+(.*)$", multiLine: true);

class _StudioGuideState extends State<StudioGuide> {
  final TextEditingController _query = TextEditingController();
  int _section = 0;

  // The topic being read, or null for the list, and the heading to be at.
  String? _topic;
  String? _anchor;

  // Counts the links followed, so that each starts its article anew.
  int _followed = 0;

  // Where each link was followed from, the latest last.
  final List<({int section, String topic, double offset})> _back = [];

  ScrollController _scroll = ScrollController();

  late Map<String, List<GuideTerm>> _terms = _findTerms();

  // The name under the pointer, and where the pointer is in the guide.
  ({String term, Offset at, Size within})? _hovered;

  Map<String, List<GuideTerm>> _findTerms() {
    final terms = <String, List<GuideTerm>>{};
    if (!widget.linkTerms) return terms;
    for (final (i, section) in widget.sections.indexed) {
      guideTerms(section.topics, section: i).forEach(
        (term, found) => (terms[term] ??= []).addAll(found),
      );
    }
    return terms;
  }

  @override
  void initState() {
    super.initState();
    if (widget.request case final asked?) {
      _topic = asked.topic;
      _section = asked.section;
    }
  }

  @override
  void didUpdateWidget(StudioGuide old) {
    super.didUpdateWidget(old);
    if (widget.request case final asked? when !identical(asked, old.request)) {
      _open(asked.topic, section: asked.section);
    }
    final same =
        old.linkTerms == widget.linkTerms &&
        listEquals(
          [for (final s in old.sections) ...s.topics.map((t) => t.markdown)],
          [for (final s in widget.sections) ...s.topics.map((t) => t.markdown)],
        );
    if (!same) _terms = _findTerms();
  }

  @override
  void dispose() {
    _query.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _show(
    String? id, {
    String? anchor,
    int? section,
    double offset = 0,
  }) => setState(() {
    _section = section ?? _section;
    _topic = id;
    _anchor = anchor;
    _followed++;
    _hovered = null;
    // Each article scrolls by itself: the old one lets go of its controller
    // once it is gone.
    final old = _scroll;
    _scroll = ScrollController(initialScrollOffset: offset);
    WidgetsBinding.instance.addPostFrameCallback((_) => old.dispose());
  });

  /// Picks a topic, which starts anew: there is nothing to go back to.
  void _open(String? id, {int? section}) {
    _back.clear();
    _show(id, section: section);
  }

  /// Follows a link, keeping the place it was followed from.
  void _go(String id, {required int section, String? anchor}) {
    if (_topic case final from?) {
      _back.add((
        section: _section,
        topic: from,
        offset: _scroll.hasClients ? _scroll.offset : 0,
      ));
    }
    _show(id, anchor: anchor, section: section);
  }

  void _goBack() {
    final to = _back.removeLast();
    _show(to.topic, section: to.section, offset: to.offset);
  }

  void _toTerm(String term) {
    final to = _terms[term]!.first;
    _go(to.topic, section: to.section, anchor: termAnchor(term));
  }

  void _hover(String? term, Offset at) {
    final box = context.findRenderObject();
    setState(() {
      _hovered = term == null || box is! RenderBox
          ? null
          : (term: term, at: box.globalToLocal(at), within: box.size);
    });
  }

  // To a topic by its id, or to the one that has the heading; anything else
  // leaves the guide.
  void _follow(String href) {
    final anchor = href.startsWith("#") ? href.substring(1) : null;
    for (final (i, section) in widget.sections.indexed) {
      for (final topic in section.topics) {
        final found = anchor == null
            ? topic.id == href
            : _headings
                  .allMatches(topic.markdown)
                  .any((m) => _slug(m[1]!) == anchor);
        if (found) return _go(topic.id, anchor: anchor, section: i);
      }
    }
    widget.onLink(href);
  }

  MarkdownStyle _style({required bool narrow}) {
    const size = 13.5;
    return MarkdownStyle(
      body: AmpedText.base.copyWith(color: context.amped.text, fontSize: size),
      code: AmpedText.code(
        size: 12,
        lineHeight: 12 * 1.55,
        color: context.amped.text,
      ),
      link: TextStyle(
        color: context.amped.accentSoft,
        decoration: TextDecoration.underline,
        decorationColor: context.amped.accentSoft,
      ),
      line: context.amped.line,
      codeBackground: context.amped.code,
      heading: (rem) => AmpedText.rem(
        rem * size / 16,
        weight: FontWeight.w700,
        height: 1.2,
        color: context.amped.text,
      ),
      highlight: widget.highlight,
      fitTables: narrow,
    );
  }

  @override
  Widget build(BuildContext context) {
    final at = _section < widget.sections.length ? _section : 0;
    final section = widget.sections[at];
    final topic = section.topics.where((t) => t.id == _topic).firstOrNull;
    final column = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PanelHeader(title: widget.title, actions: widget.actions),
        if (widget.sections.length > 1) ...[
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: StudioTabs(
              labels: [for (final s in widget.sections) s.label],
              selected: at,
              onSelected: (i) => _open(null, section: i),
            ),
          ),
          const SizedBox(height: 8),
        ],
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: topic == null
              ? AmpedTextField(
                  controller: _query,
                  semanticLabel: widget.searchLabel,
                  hint: widget.searchLabel,
                  onChanged: (_) => setState(() {}),
                )
              : Row(
                  children: [
                    if (_back.isNotEmpty) ...[
                      StudioButton(
                        label: "Back",
                        compact: true,
                        onPressed: _goBack,
                      ),
                      const SizedBox(width: 8),
                    ],
                    StudioButton(
                      label: section.allLabel,
                      compact: true,
                      onPressed: () => _open(null),
                    ),
                  ],
                ),
        ),
        const SizedBox(height: 8),
        Expanded(
          child: topic == null
              ? _TopicList(
                  topics: section.topics,
                  query: _query.text.trim(),
                  noMatches: widget.noMatches,
                  onOpen: _open,
                )
              : LayoutBuilder(
                  key: ValueKey((topic.id, _followed)),
                  builder: (context, box) {
                    final style = _style(narrow: box.maxWidth < 500);
                    // All of its text can be selected and copied.
                    return SelectableRegion(
                      selectionControls: emptyTextSelectionControls,
                      child: SingleChildScrollView(
                        controller: _scroll,
                        padding: const EdgeInsets.fromLTRB(12, 4, 12, 32),
                        child:
                            topic.article?.call(context, style, _follow) ??
                            MarkdownView(
                              markdown: topic.markdown,
                              style: style,
                              anchor: _anchor,
                              onLink: _follow,
                              terms: _terms.keys.toSet(),
                              onTerm: widget.linkTerms ? _toTerm : null,
                              onTermHover: _hover,
                            ),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
    final hovered = _hovered;
    return Stack(
      fit: StackFit.passthrough,
      children: [
        column,
        if (hovered != null) _TermCard(hovered, _terms[hovered.term]!),
      ],
    );
  }
}

/// The rows that define the name under the pointer, beside it.
class _TermCard extends StatelessWidget {
  const _TermCard(this.hovered, this.found);

  final ({String term, Offset at, Size within}) hovered;
  final List<GuideTerm> found;

  @override
  Widget build(BuildContext context) {
    final (:term, :at, :within) = hovered;
    final width = within.width < 300 ? within.width - 16 : 284.0;
    // Under the pointer, or over it in the lower half.
    final below = at.dy < within.height / 2;
    return Positioned(
      left: (at.dx - width / 2).clamp(8, within.width - width - 8),
      top: below ? at.dy + 16 : null,
      bottom: below ? null : within.height - at.dy + 16,
      width: width,
      // The pointer stays on the name, not on what it brought up.
      child: IgnorePointer(
        child: Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: context.amped.code,
            border: Border.all(color: context.amped.line),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final (i, one) in found.take(3).indexed)
                Padding(
                  padding: EdgeInsets.only(top: i == 0 ? 0 : 6),
                  child: Text(
                    one.entry,
                    style: AmpedText.base.copyWith(
                      color: context.amped.text,
                      fontSize: 12.5,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The topics that say what is searched for.
class _TopicList extends StatelessWidget {
  const _TopicList({
    required this.topics,
    required this.query,
    required this.noMatches,
    required this.onOpen,
  });

  final List<GuideTopic> topics;
  final String query;
  final String noMatches;
  final ValueChanged<String> onOpen;

  @override
  Widget build(BuildContext context) {
    final sought = query.toLowerCase();
    final found = [
      for (final topic in topics)
        if (topic.title.toLowerCase().contains(sought) ||
            topic.markdown.toLowerCase().contains(sought))
          topic,
    ];
    if (found.isEmpty && topics.isNotEmpty) {
      return Padding(
        padding: const EdgeInsets.all(12),
        child: Text(
          noMatches,
          style: AmpedText.base.copyWith(
            color: context.amped.text,
            fontSize: 13,
          ),
        ),
      );
    }
    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(6, 0, 6, 24),
      itemCount: found.length,
      itemBuilder: (context, i) {
        final topic = found[i];
        final note = topic.note?.call(query);
        return Pressable(
          onPressed: () => onOpen(topic.id),
          builder: (context, state) => Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 7),
            decoration: BoxDecoration(
              color: state.hovered || state.focused
                  ? context.amped.controlHover
                  : null,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  topic.title,
                  style: AmpedText.base.copyWith(
                    color: context.amped.text,
                    fontSize: 13.5,
                  ),
                ),
                if (note != null)
                  Text(
                    note,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AmpedText.rem(0.75, color: context.amped.muted),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}

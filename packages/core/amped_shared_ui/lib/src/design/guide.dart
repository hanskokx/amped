import "package:amped_theme/amped_theme.dart";
import "package:flutter/widgets.dart";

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

/// The reference a studio shows while its user works: topics to pick from,
/// searched by what they say, and the article of the one picked.
class StudioGuide extends StatefulWidget {
  const StudioGuide({
    required this.title,
    required this.sections,
    required this.searchLabel,
    required this.noMatches,
    required this.highlight,
    required this.onLink,
    this.actions = const [],
    super.key,
  });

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

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  void _open(String? id, {String? anchor, int? section}) => setState(() {
    _section = section ?? _section;
    _topic = id;
    _anchor = anchor;
    _followed++;
  });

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
        if (found) return _open(topic.id, anchor: anchor, section: i);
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
    return Column(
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
              : Align(
                  alignment: Alignment.centerLeft,
                  child: StudioButton(
                    label: section.allLabel,
                    compact: true,
                    onPressed: () => _open(null),
                  ),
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
                        padding: const EdgeInsets.fromLTRB(12, 4, 12, 32),
                        child:
                            topic.article?.call(context, style, _follow) ??
                            MarkdownView(
                              markdown: topic.markdown,
                              style: style,
                              anchor: _anchor,
                              onLink: _follow,
                            ),
                      ),
                    );
                  },
                ),
        ),
      ],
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

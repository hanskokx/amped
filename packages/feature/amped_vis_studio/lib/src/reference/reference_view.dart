import "package:amped_preset/amped_preset.dart";
import "package:amped_shared_ui/design.dart";
import "package:flutter/widgets.dart";

import "../theme/colors.dart";

/// Where the reference's links to other files go: the repository.
final Uri referenceBase = Uri.parse(
  "https://github.com/hanskokx/amped/tree/main/packages/amped_preset/doc/",
);

/// The language reference: the Markdown of the file the engine is documented
/// in, in the studios' shared guide, a topic for each of its sections.
class ReferenceView extends StatelessWidget {
  const ReferenceView({
    required this.markdown,
    required this.onLink,
    this.actions = const [],
    super.key,
  });

  final String markdown;

  /// Told of a link that leaves the reference.
  final ValueChanged<Uri> onLink;

  /// Beside the guide's title.
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) => StudioGuide(
    title: "Reference",
    searchLabel: "Search the reference",
    noMatches: "Nothing in the reference matches.",
    actions: actions,
    linkTerms: true,
    highlight: (code) => _colored(code, context.amped),
    onLink: (href) => onLink(referenceBase.resolve(href)),
    sections: [
      GuideSection(
        label: "Reference",
        allLabel: "All topics",
        topics: _topics(markdown),
      ),
    ],
  );
}

/// The document's sections: what comes before its first `##` heading, and one
/// for each of them.
List<GuideTopic> _topics(String markdown) {
  final parts = <List<String>>[[]];
  var fenced = false;
  for (final line in markdown.split("\n")) {
    if (line.startsWith("```")) fenced = !fenced;
    if (!fenced && line.startsWith("## ")) parts.add([]);
    parts.last.add(line);
  }
  return [
    for (final (i, lines) in parts.indexed)
      if (lines.any((line) => line.trim().isNotEmpty))
        GuideTopic(
          id: "$i",
          title: lines.first.replaceFirst(RegExp(r"^#+\s*"), ""),
          markdown: lines.join("\n"),
        ),
  ];
}

/// [code] in the preset language's colors.
List<InlineSpan> _colored(String code, AmpedPalette palette) {
  final spans = <InlineSpan>[];
  var at = 0;
  for (final span in highlightPreset(code)) {
    if (span.start > at) {
      spans.add(TextSpan(text: code.substring(at, span.start)));
    }
    spans.add(
      TextSpan(
        text: code.substring(span.start, span.end),
        style: TextStyle(color: palette.syntax[span.kind.name]),
      ),
    );
    at = span.end;
  }
  if (at < code.length) spans.add(TextSpan(text: code.substring(at)));
  return spans;
}

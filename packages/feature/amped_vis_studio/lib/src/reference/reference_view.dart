import "package:amped_preset/amped_preset.dart";
import "package:amped_studio_ui/amped_studio_ui.dart";
import "package:flutter/widgets.dart";

import "../theme/colors.dart";
import "../theme/text.dart";

/// Where the reference's links to other files go: the repository.
final Uri referenceBase = Uri.parse(
  "https://github.com/hanskokx/amped/tree/main/packages/amped_preset/doc/",
);

/// The language reference: the Markdown of the file the engine is
/// documented in, as widgets, with a table of contents before its first
/// section.
class ReferenceView extends StatelessWidget {
  const ReferenceView({
    required this.markdown,
    required this.onLink,
    super.key,
  });

  final String markdown;

  /// Told of a link that leaves the reference.
  final ValueChanged<Uri> onLink;

  @override
  Widget build(BuildContext context) => MarkdownView(
    markdown: markdown,
    onLink: (href) => onLink(referenceBase.resolve(href)),
    style: MarkdownStyle(
      body: AmpedText.base.copyWith(fontSize: 0.93 * 16),
      code: AmpedText.code(size: 12.5, lineHeight: 12.5 * 1.55),
      link: const TextStyle(
        color: AmpedColors.accentSoft,
        decoration: TextDecoration.underline,
        decorationColor: AmpedColors.accentSoft,
      ),
      line: AmpedColors.line,
      codeBackground: AmpedColors.code,
      heading: (rem) =>
          AmpedText.rem(rem, weight: FontWeight.w700, height: 1.2),
      highlight: _colored,
      contentsLabel: "Contents",
    ),
  );
}

/// [code] in the preset language's colors.
List<InlineSpan> _colored(String code) {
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
  return spans;
}

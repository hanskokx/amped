import "package:amped_maki/amped_maki_core.dart";
import "package:amped_studio_ui/amped_studio_ui.dart";
import "package:material_ui/material_ui.dart";

import "../editor/maki_code_controller.dart";

/// How a guide looks in the theme around it. Code blocks are colored as Maki;
/// XML in them comes out plain where the tokens do not fit.
MarkdownStyle guideStyle(ThemeData theme) {
  final scheme = theme.colorScheme;
  final body = TextStyle(fontSize: 13, height: 1.45, color: scheme.onSurface);
  final colors = MakiSyntaxColors.of(scheme);
  return MarkdownStyle(
    body: body,
    code: const TextStyle(
      fontFamily: "monospace",
      fontFamilyFallback: ["Menlo", "Consolas", "Courier New"],
      fontSize: 12,
    ),
    link: TextStyle(
      color: scheme.primary,
      decoration: TextDecoration.underline,
      decorationColor: scheme.primary,
    ),
    line: theme.dividerColor,
    codeBackground: scheme.surfaceContainerHighest,
    heading: (rem) => body.copyWith(
      fontSize: 13 * rem * 1.05,
      fontWeight: FontWeight.w700,
      height: 1.2,
    ),
    highlight: (code) => _colored(code, colors),
    fitTables: true,
  );
}

List<InlineSpan> _colored(String code, MakiSyntaxColors colors) {
  // XML has no Maki words in it worth coloring.
  if (code.trimLeft().startsWith("<")) return [TextSpan(text: code)];
  final spans = <InlineSpan>[];
  var at = 0;
  for (final token in tokenizeMaki(code)) {
    if (token.start > at) {
      spans.add(TextSpan(text: code.substring(at, token.start)));
    }
    spans.add(
      TextSpan(
        text: token.text(code),
        style: TextStyle(color: colors.forKind(token.kind)),
      ),
    );
    at = token.end;
  }
  if (at < code.length) spans.add(TextSpan(text: code.substring(at)));
  return spans;
}

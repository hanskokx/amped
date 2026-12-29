import "package:amped_platform_ui/amped_platform_ui.dart";
import "package:material_ui/material_ui.dart";

/// A titled, outlined box of text a skin carries, scrolling past a few lines;
/// nothing where [text] is empty.
class SkinTextBox extends StatefulWidget {
  const SkinTextBox({
    required this.title,
    required this.text,
    this.collapsible = true,
    this.initiallyExpanded = true,
    super.key,
  });

  final String title;
  final String? text;

  /// Whether the heading folds the text away.
  final bool collapsible;
  final bool initiallyExpanded;

  @override
  State<SkinTextBox> createState() => _SkinTextBoxState();
}

class _SkinTextBoxState extends State<SkinTextBox> {
  late bool _expanded = widget.initiallyExpanded;

  @override
  Widget build(BuildContext context) {
    final text = widget.text?.trim();
    if (text == null || text.isEmpty) return const SizedBox.shrink();
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: DecoratedBox(
        decoration: BoxDecoration(
          border: Border.all(color: theme.dividerColor),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            PlatformInkWell(
              borderRadius: BorderRadius.circular(8),
              onTap: widget.collapsible
                  ? () => setState(() => _expanded = !_expanded)
                  : null,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        widget.title,
                        style: theme.textTheme.labelMedium,
                      ),
                    ),
                    if (widget.collapsible)
                      PlatformGlyph(
                        _expanded ? Icons.expand_less : Icons.expand_more,
                        size: 18,
                      ),
                  ],
                ),
              ),
            ),
            if (_expanded)
              ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 120),
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(10, 0, 10, 10),
                  child: PlatformSelectableText(
                    text,
                    style: theme.textTheme.bodySmall,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

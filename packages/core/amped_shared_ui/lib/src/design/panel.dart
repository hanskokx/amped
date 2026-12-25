import "package:amped_theme/amped_theme.dart";
import "package:flutter/widgets.dart";

/// A line of small print.
class Hint extends StatelessWidget {
  const Hint(this.text, {this.hot = false, super.key});

  final String text;

  /// Lit up, as the line under the editor is when something needs saying.
  final bool hot;

  @override
  Widget build(BuildContext context) => Text(
    text,
    style: AmpedText.rem(
      0.85,
      color: hot ? context.amped.hot : context.amped.muted,
    ),
  );
}

/// A box beside the preview, with a heading.
class StudioPanel extends StatelessWidget {
  const StudioPanel({
    required this.title,
    required this.children,
    this.action,
    super.key,
  });

  final String title;
  final List<Widget> children;

  /// A small control across from the title, such as a reset button.
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: context.amped.card,
        border: Border.all(color: context.amped.line),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Flexible(
                  child: Text(
                    title,
                    style: AmpedText.rem(
                      1.05,
                      weight: FontWeight.w700,
                      height: 1.2,
                      color: context.amped.text,
                    ),
                  ),
                ),
                ?action,
              ],
            ),
          ),
          ...children,
        ],
      ),
    );
  }
}

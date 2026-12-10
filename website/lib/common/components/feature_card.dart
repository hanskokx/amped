import "package:amped_website/common/components/equalizer_bars.dart";
import "package:amped_website/common/styles/colors.dart";
import "package:amped_website/common/styles/reveal.dart";
import "package:jaspr/dom.dart";
import "package:jaspr/jaspr.dart";

/// A titled card that reveals itself. Pointed at, its outline lights up and
/// its [EqualizerBars], if it has them, play.
class FeatureCard extends StatelessComponent {
  const FeatureCard({
    required this.title,
    required this.description,
    this.delayMs = 120,
    this.bars = false,
    this.footer,
    super.key,
  });

  final String title;
  final String description;
  final int delayMs;

  /// Whether the card opens with an equalizer.
  final bool bars;

  /// Something under the text, kept at the card's bottom edge.
  final Component? footer;

  @override
  Component build(BuildContext context) {
    return Reveal(
      classes: "feature-card",
      delayMs: delayMs,
      styles: Styles(
        display: Display.flex,
        padding: Spacing.all(24.px),
        border: Border.all(style: BorderStyle.solid, color: AppColors.line, width: 1.px),
        radius: BorderRadius.circular(16.px),
        flexDirection: FlexDirection.column,
        backgroundColor: AppColors.card,
      ),
      [
        if (bars) const EqualizerBars(),
        h3(
          styles: Styles(
            margin: Margin.only(top: bars ? 14.px : Unit.zero, bottom: bars ? 4.px : 6.px),
          ),
          [Component.text(title)],
        ),
        p(
          styles: const Styles(margin: Spacing.zero, color: AppColors.muted),
          [Component.text(description)],
        ),
        ?footer,
      ],
    );
  }

  @css
  static List<StyleRule> get styles => [
    css(".feature-card:hover").styles(
      border: Border.all(style: BorderStyle.solid, color: AppColors.accentSoftest, width: 1.px),
    ),
    ...EqualizerBars.playWhen(".feature-card:hover"),
  ];
}

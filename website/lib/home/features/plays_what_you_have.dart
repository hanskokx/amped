import "package:amped_website/common/components/feature_card.dart";
import "package:amped_website/common/components/section_title.dart";
import "package:amped_website/common/components/shine.dart";
import "package:amped_website/common/styles/columns.dart";
import "package:amped_website/common/styles/reveal.dart";
import "package:amped_website/home/features/feature.dart";
import "package:jaspr/dom.dart";
import "package:jaspr/jaspr.dart";

/// What Amped does, one card each. Pointed at, a card's equalizer plays.
class PlaysWhatYouHave extends StatelessComponent {
  const PlaysWhatYouHave({super.key});

  @override
  Component build(BuildContext context) {
    return Component.fragment([
      Reveal(
        tag: "h2",
        styles: SectionTitle.styles,
        const [Shine("Plays"), Component.text(" what you have.")],
      ),
      div(classes: "features-grid", [
        for (final (int n, feature) in Feature.values.indexed)
          FeatureCard(
            title: feature.title,
            description: feature.description,
            delayMs: 120 + 120 * (n % 3),
            bars: true,
          ),
      ]),
    ]);
  }

  @css
  static List<StyleRule> get styles => [
    css(".features-grid").styles(
      display: Display.grid,
      margin: Margin.only(top: 32.px),
      gridTemplate: Columns.equal(3),
      gap: Gap.all(18.px),
    ),
    css.media(const MediaQuery.raw("(max-width: 860px)"), [
      css(".features-grid").styles(gridTemplate: Columns.single),
    ]),
  ];
}

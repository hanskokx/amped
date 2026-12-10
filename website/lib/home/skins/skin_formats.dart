import "package:amped_website/common/components/feature_card.dart";
import "package:amped_website/common/components/more_link.dart";
import "package:amped_website/common/styles/columns.dart";
import "package:amped_website/home/skins/skin_format.dart";
import "package:jaspr/dom.dart";
import "package:jaspr/jaspr.dart";

/// One card for each family of skins.
class SkinFormats extends StatelessComponent {
  const SkinFormats({super.key});

  @override
  Component build(BuildContext context) {
    return div(
      classes: "skin-formats",
      [
        for (final (int i, format) in SkinFormat.values.indexed)
          FeatureCard(
            title: format.title,
            description: format.description,
            delayMs: 120 + 120 * (i % 2),
            // The link sits at the bottom, level with its neighbor's.
            footer: MoreLink(
              format.linkLabel,
              href: format.url,
              layout: Styles(
                padding: Padding.only(top: 14.px),
                margin: const Margin.only(top: Unit.auto),
                alignSelf: AlignSelf.start,
              ),
            ),
          ),
      ],
    );
  }

  @css
  static List<StyleRule> get styles => [
    css(".skin-formats").styles(
      display: Display.grid,
      gridTemplate: Columns.equal(2),
      gap: Gap.all(18.px),
    ),
    css.media(const MediaQuery.raw("(max-width: 860px)"), [
      css(".skin-formats").styles(gridTemplate: Columns.single),
    ]),
  ];
}

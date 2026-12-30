import "package:amped_website/common/components/chips.dart";
import "package:amped_website/common/components/more_link.dart";
import "package:amped_website/common/links.dart";
import "package:amped_website/common/styles/colors.dart";
import "package:amped_website/common/styles/linear_gradient.dart";
import "package:amped_website/common/styles/reveal.dart";
import "package:amped_website/home/skins/skin_image_format.dart";
import "package:jaspr/dom.dart";
import "package:jaspr/jaspr.dart";

/// Tells people they can draw a skin in a picture format of their choice.
class MakeYourOwn extends StatelessComponent {
  const MakeYourOwn({super.key});

  @override
  Component build(BuildContext context) {
    return Reveal(
      classes: "make-your-own",
      [
        div(
          styles: Styles(flex: Flex(grow: 1, shrink: 1, basis: 380.px)),
          [
            h3(
              styles: Styles(
                margin: Margin.only(top: Unit.zero, bottom: 4.px),
                fontSize: 1.4.rem,
              ),
              const [Component.text("Make your own.")],
            ),
            const p(
              styles: Styles(margin: Spacing.zero, color: AppColors.muted),
              [
                Component.text(
                  "Amped has a Skin Studio built in, for classic and modern "
                  "skins, on macOS, Windows and Linux. Your artwork doesn't "
                  "have to be .bmp anymore: a classic-style skin takes PNG, "
                  "JPG and GIF too, so main.png stands in for main.bmp.",
                ),
              ],
            ),
            MoreLink(
              "Read the skin guide",
              href: Links.skinGuide,
              newTab: false,
              layout: Styles(margin: Margin.only(top: 14.px)),
            ),
          ],
        ),
        const Chips(SkinImageFormat.values),
      ],
    );
  }

  @css
  static List<StyleRule> get styles => [
    css(".make-your-own").styles(
      display: Display.flex,
      padding: Spacing.all(28.px),
      margin: Margin.only(top: 18.px, bottom: 96.px),
      border: Border.all(
        style: BorderStyle.solid,
        color: const Color.rgba(181, 140, 255, 0.45),
        width: 1.px,
      ),
      radius: BorderRadius.circular(16.px),
      flexWrap: FlexWrap.wrap,
      justifyContent: JustifyContent.spaceBetween,
      alignItems: AlignItems.center,
      gap: Gap(row: 18.px, column: 40.px),
      backgroundImage: LinearGradientStyle(
        angle: 120.deg,
        stops: [const Color.rgba(139, 77, 255, 0.18), const Color.rgba(255, 178, 62, 0.08)],
      ),
    ),
    css.media(const MediaQuery.raw("(max-width: 860px)"), [
      css(".make-your-own").styles(margin: Margin.only(bottom: 64.px)),
    ]),
  ];
}

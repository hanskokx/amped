import "package:amped_website/common/download/download.dart";
import "package:amped_website/common/links.dart";
import "package:amped_website/common/styles/colors.dart";
import "package:jaspr/dom.dart";
import "package:jaspr/jaspr.dart";

/// The button to Amped's page in the webOS App Museum, drawn like a store's
/// badge, and what to know before following it.
class WebOsMuseum extends StatelessComponent {
  const WebOsMuseum({super.key});

  @override
  Component build(BuildContext context) {
    return div(
      styles: Styles(
        margin: Margin.only(top: 24.px, bottom: 16.px),
      ),
      [
        const a(
          href: Links.webOsMuseum,
          // A picture link, so without the arrow other links out get.
          classes: "webos-badge picture-link",
          target: Target.blank,
          [
            img(src: "/images/webos-museum.png", alt: ""),
            span([
              small([Component.text("Get it from the")]),
              strong([Component.text("webOS App Museum")]),
            ]),
          ],
        ),
        p(
          styles: Styles(
            maxWidth: 30.em,
            margin: Margin.only(top: 12.px, bottom: Unit.zero, left: Unit.auto, right: Unit.auto),
            color: AppColors.muted,
            fontSize: 0.9.rem,
          ),
          const [
            Component.text(
              "The webOS release is version ${Download.webOsVersion}. It is "
              "updated separately from the others. Its source is on the ",
            ),
            a(href: Links.webOsSource, target: Target.blank, [Component.text("webOS branch")]),
            Component.text("."),
          ],
        ),
      ],
    );
  }

  @css
  static List<StyleRule> get styles => [
    // The same height and black as Google Play's badge.
    css(".webos-badge").styles(
      display: Display.inlineFlex,
      height: 48.px,
      padding: Padding.symmetric(horizontal: 12.px),
      boxSizing: BoxSizing.borderBox,
      border: Border.all(color: const Color("#a6a6a6"), width: 1.px),
      radius: BorderRadius.circular(7.px),
      alignItems: AlignItems.center,
      gap: Gap.all(8.px),
      color: const Color("#fff"),
      textAlign: TextAlign.left,
      textDecoration: TextDecoration.none,
      lineHeight: 1.15.em,
      backgroundColor: const Color("#000"),
    ),
    css(".webos-badge img").styles(width: 40.px, height: 40.px),
    css(".webos-badge span").styles(display: Display.flex, flexDirection: FlexDirection.column),
    css(".webos-badge small").styles(
      fontSize: 10.px,
      textTransform: TextTransform.upperCase,
      letterSpacing: 0.04.em,
    ),
    css(".webos-badge strong").styles(fontSize: 18.px),
  ];
}

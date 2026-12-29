import "package:amped_website/common/styles/colors.dart";
import "package:amped_website/common/styles/columns.dart";
import "package:amped_website/common/styles/reveal.dart";
import "package:jaspr/dom.dart";
import "package:jaspr/jaspr.dart";

/// Points people to the skin browser inside Amped, with a picture of it.
class BrowseSkins extends StatelessComponent {
  const BrowseSkins({super.key});

  @override
  Component build(BuildContext context) {
    return Reveal(
      classes: "browse-skins",
      [
        div([
          h3(
            styles: Styles(
              margin: Margin.only(top: Unit.zero, bottom: 8.px),
              fontSize: 1.4.rem,
            ),
            const [Component.text("Browse skins right in Amped.")],
          ),
          const p(
            styles: Styles(margin: Spacing.zero, color: AppColors.muted),
            [
              Component.text(
                "Open Preferences and choose Browser, under Skins. Search "
                "over a hundred thousand skins, look at one up close and put it on "
                "with one click. On a computer you can browse classic, modern "
                "and Audacious skins; phones and tablets browse classic ones.",
              ),
            ],
          ),
        ]),
        const Component.element(
          tag: "picture",
          children: [
            source(
              attributes: {
                "srcset": "images/skin-browser.webp",
                "type": "image/webp",
              },
            ),
            img(
              src: "images/skin-browser.png",
              alt: "Amped's skin browser, with a grid of skins to preview and install",
              width: 1276,
              height: 1024,
              attributes: {"loading": "lazy"},
            ),
          ],
        ),
      ],
    );
  }

  @css
  static List<StyleRule> get styles => [
    css(".browse-skins").styles(
      display: Display.grid,
      margin: Margin.symmetric(vertical: 48.px),
      alignItems: AlignItems.center,
      gridTemplate: Columns.ratio(0.8, 1.2),
      gap: Gap.all(48.px),
    ),
    css(".browse-skins img").styles(
      display: Display.block,
      width: 100.percent,
      height: Unit.auto,
      border: Border.all(
        style: BorderStyle.solid,
        color: const Color.rgba(181, 140, 255, 0.45),
        width: 1.px,
      ),
      radius: BorderRadius.circular(16.px),
      // A picture of the app, scaled down: unlike the skins, smoothed.
      raw: {"image-rendering": "auto"},
    ),
    css.media(const MediaQuery.raw("(max-width: 860px)"), [
      css(".browse-skins").styles(gridTemplate: Columns.single, gap: Gap.all(24.px)),
    ]),
  ];
}

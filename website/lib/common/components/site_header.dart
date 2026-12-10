import "package:amped_website/common/components/header_edge.dart";
import "package:amped_website/common/components/site_nav.dart";
import "package:amped_website/common/styles/colors.dart";
import "package:amped_website/common/styles/wrap.dart";
import "package:jaspr/dom.dart";
import "package:jaspr/jaspr.dart";

/// The top bar: Amped's name and the links to each part of the site. It stays
/// pinned to the top of the window while the page scrolls under its glass.
class SiteHeader extends StatelessComponent {
  const SiteHeader({required this.home, required this.studio, required this.studioPath, super.key});

  /// Whether this is the landing page. From any other page, the section links
  /// lead back to the landing page.
  final bool home;

  /// Whether this is the visualizer studio.
  final bool studio;

  /// Where the visualizer studio is served.
  final String studioPath;

  /// How tall the bar is: as tall as the media ticker, one line of text with
  /// 16px above and below it.
  static const String _height = "calc(1.55rem + 32px)";

  /// The bar's height with its bottom outline (drawn by [HeaderEdge]), which
  /// anchored sections and other pinned things keep clear of.
  static const String _clearance = "calc(1.55rem + 33px)";

  @override
  Component build(BuildContext context) {
    return header(
      styles: Styles(
        position: const Position.sticky(top: Unit.zero),
        zIndex: const ZIndex(20),
        backdropFilter: Filter.list([Filter.blur(16.px), const Filter.saturate(1.4)]),
        backgroundColor: AppColors.background.withOpacity(0.62),
      ),
      [
        Wrap([
          div(
            styles: Styles(
              display: Display.flex,
              height: const Unit.expression(_height),
              justifyContent: JustifyContent.spaceBetween,
              alignItems: AlignItems.center,
              gap: Gap.all(24.px),
            ),
            [
              a(
                styles: Styles(
                  display: Display.flex,
                  alignItems: AlignItems.center,
                  gap: Gap.all(10.px),
                  color: AppColors.text,
                  fontSize: 1.15.rem,
                  fontWeight: FontWeight.w800,
                  textDecoration: TextDecoration.none,
                ),
                href: "/",
                const [
                  img(src: "images/amped.png", alt: "Amped logo", width: 28, height: 28),
                  Component.text("Amped"),
                ],
              ),
              SiteNav(
                home: home,
                studio: studio,
                studioPath: studioPath,
              ),
            ],
          ),
        ]),
        const HeaderEdge(),
      ],
    );
  }

  @css
  static List<StyleRule> get styles => [
    // Custom properties have no typed equivalent. The studio's pinned editor
    // reads this to sit below the bar.
    css(":root").styles(raw: {"--header-height": _clearance}),
    // Links to a section stop below the bar instead of under it.
    css("html").styles(raw: {"scroll-padding-top": "var(--header-height)"}),
  ];
}

import "package:amped_website/common/components/shine.dart";
import "package:amped_website/common/styles/colors.dart";
import "package:amped_website/common/styles/wrap.dart";
import "package:amped_website/home/hero/downloads/downloads_section.dart";
import "package:amped_website/home/hero/hero_provider.dart";
import "package:amped_website/home/hero/player.dart";
import "package:jaspr/dom.dart";
import "package:jaspr/jaspr.dart";

/// Text and downloads on the left, the player on the right, their tops level
/// so that the player stays put as the downloads change height. When the row is too
/// narrow for both at their minimum widths, the player wraps below.
///
/// There is no breakpoint: the wrap is decided by the flex bases below, so it
/// follows the available width rather than a device size.
class Hero extends StatelessComponent {
  /// The text column won't be squeezed below this before the player wraps.
  static const _textBasis = 440;

  /// The player's width when it has room, and the most it grows to.
  static const _playerBasis = 320;
  static const _playerMax = 400;

  @override
  Component build(BuildContext context) {
    return HeroProvider(
      section(
        classes: "hero",
        styles: Wrap.styles.combine(
          Styles(
            display: Display.flex,
            padding: Padding.only(top: 40.px, bottom: 72.px),
            flexWrap: FlexWrap.wrap,
            alignItems: AlignItems.start,
            gap: Gap.all(48.px),
          ),
        ),
        [
          div(
            styles: Styles(
              minWidth: 0.px,
              flex: Flex(grow: 1.15, shrink: 1, basis: _textBasis.px),
            ),
            [
              h1(
                styles: Styles(
                  margin: Margin.zero,
                  fontSize: const Unit.expression("clamp(3rem, 8vw, 5.6rem)"),
                  letterSpacing: (-0.035).em,
                  lineHeight: const Unit.expression("0.98"),
                ),
                const [
                  Component.text("Crank "),
                  Shine("it up."),
                ],
              ),
              p(
                classes: "lead",
                styles: Styles(
                  maxWidth: 32.em,
                  color: AppColors.muted,
                  fontSize: 1.2.rem,
                ),
                const [
                  Component.text(
                    "A music player for your computer, phone and tablet that plays "
                    "from anywhere and wears any skin.",
                  ),
                ],
              ),

              const DownloadsSection(),
            ],
          ),
          div(
            styles: Styles(
              minWidth: 0.px,
              maxWidth: _playerMax.px,
              margin: const Margin.symmetric(horizontal: Unit.auto),
              // Centered in the row when it wraps below the text.
              flex: Flex(grow: 0.85, shrink: 1, basis: _playerBasis.px),
            ),
            const [
              Player(
                "classic",
                "Amped's classic skin, with its player, equalizer and playlist "
                    "windows",
                width: 1100,
                height: 1856,
                skinWidth: 275,
              ),
            ],
          ),
        ],
      ),
    );
  }

  @css
  static List<StyleRule> get styles => [
    // On a narrow screen the text and the player are centered together.
    css.media(MediaQuery.all(maxWidth: 860.px), [
      css(".hero").styles(textAlign: TextAlign.center),
      css(".hero .lead").styles(margin: const Margin.symmetric(horizontal: Unit.auto)),
    ]),
  ];
}

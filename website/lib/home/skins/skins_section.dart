import "package:amped_website/common/components/note.dart";
import "package:amped_website/common/components/section_title.dart";
import "package:amped_website/common/components/shine.dart";
import "package:amped_website/common/styles/colors.dart";
import "package:amped_website/common/styles/columns.dart";
import "package:amped_website/common/styles/reveal.dart";
import "package:amped_website/common/styles/wrap.dart";
import "package:amped_website/home/skins/browse_skins.dart";
import "package:amped_website/home/skins/make_your_own.dart";
import "package:amped_website/home/skins/modern_player.dart";
import "package:amped_website/home/skins/skin_formats.dart";
import "package:jaspr/dom.dart";
import "package:jaspr/jaspr.dart";

/// The skins Amped wears, and how to make one.
class SkinsSection extends StatelessComponent {
  const SkinsSection({super.key});

  @override
  Component build(BuildContext context) {
    return section(id: "skins", [
      Wrap([
        div(
          classes: "skins-intro",
          [
            Reveal([
              const SectionTitle([Component.text("Wear any "), Shine("skin.")]),
              p(
                styles: Styles(color: AppColors.muted, fontSize: 1.1.rem),
                const [
                  Component.text(
                    "Bring the skins you already love, from four families. Amped "
                    "ships with a classic and a modern one to get you started.",
                  ),
                ],
              ),
              const Note(
                p([Component.text("Phones and tablets wear classic and BAMP skins.")]),
              ),
            ]),
            const Reveal(delayMs: 240, [ModernPlayer()]),
          ],
        ),
        const SkinFormats(),
        const BrowseSkins(),
        const MakeYourOwn(),
      ]),
    ]);
  }

  @css
  static List<StyleRule> get styles => [
    css(".skins-intro").styles(
      display: Display.grid,
      padding: Padding.symmetric(vertical: 96.px),
      alignItems: AlignItems.center,
      gridTemplate: Columns.ratio(1.25, 0.75),
      gap: Gap.all(48.px),
    ),
    // Side by side, the picture goes on the left. In the markup it follows the
    // text, which is the order narrow screens stack them in.
    css.media(const MediaQuery.raw("(min-width: 861px)"), [
      css(".skins-intro > :last-child").styles(order: -1),
    ]),
    css.media(const MediaQuery.raw("(max-width: 860px)"), [
      css(".skins-intro").styles(
        padding: Padding.symmetric(vertical: 64.px),
        gridTemplate: Columns.single,
      ),
    ]),
  ];
}

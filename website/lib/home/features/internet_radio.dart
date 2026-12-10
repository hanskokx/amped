import "package:amped_website/common/components/chips.dart";
import "package:amped_website/common/components/section_title.dart";
import "package:amped_website/common/components/shine.dart";
import "package:amped_website/common/styles/button.dart";
import "package:amped_website/common/styles/colors.dart";
import "package:amped_website/common/styles/columns.dart";
import "package:amped_website/common/styles/reveal.dart";
import "package:amped_website/home/features/on_air.dart";
import "package:amped_website/home/features/stream_playlist.dart";
import "package:jaspr/dom.dart";
import "package:jaspr/jaspr.dart";

/// Amped plays internet radio, and how to add a station.
class InternetRadio extends StatelessComponent {
  const InternetRadio({super.key});

  @override
  Component build(BuildContext context) {
    return Reveal(classes: "radio", [
      div([
        const SectionTitle([Component.text("Tune in to "), Shine("internet radio.")]),
        p(
          styles: Styles(color: AppColors.muted, fontSize: 1.1.rem),
          const [
            Component.text(
              "Amped plays streaming playlists. Add a station's .pls, .m3u "
              "or .m3u8 link and it plays the stream inside. SHOUTcast and "
              "Icecast stations that send song titles show you what's on "
              "right now.",
            ),
          ],
        ),
        const Chips(StreamPlaylist.values),
        Button.primary(const [
          a(href: "https://directory.shoutcast.com/", target: Target.blank, [
            Component.text("Find stations on SHOUTcast"),
          ]),
        ]),
      ]),
      const OnAir(),
    ]);
  }

  @css
  static List<StyleRule> get styles => [
    css(".radio").styles(
      display: Display.grid,
      padding: Spacing.all(48.px),
      margin: Margin.only(bottom: 96.px),
      border: Border.all(style: BorderStyle.solid, color: AppColors.line, width: 1.px),
      radius: BorderRadius.circular(24.px),
      overflow: Overflow.hidden,
      alignItems: AlignItems.center,
      gridTemplate: Columns.ratio(1.2, 0.8),
      gap: Gap.all(32.px),
      backgroundColor: AppColors.card,
    ),
    css.media(const MediaQuery.raw("(max-width: 860px)"), [
      css(".radio").styles(
        padding: Padding.symmetric(vertical: 28.px, horizontal: 22.px),
        margin: Margin.only(bottom: 64.px),
        gridTemplate: Columns.single,
        textAlign: TextAlign.center,
      ),
      css(".radio .chips").styles(justifyContent: JustifyContent.center),
    ]),
  ];
}

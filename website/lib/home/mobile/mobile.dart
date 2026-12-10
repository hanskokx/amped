import "package:amped_website/common/components/music_note_list.dart";
import "package:amped_website/common/components/section_title.dart";
import "package:amped_website/common/components/shine.dart";
import "package:amped_website/common/styles/colors.dart";
import "package:amped_website/common/styles/reveal.dart";
import "package:amped_website/common/styles/wrap.dart";
import "package:amped_website/home/mobile/mobile_screenshot.dart";
import "package:jaspr/dom.dart";
import "package:jaspr/jaspr.dart";

class Mobile extends StatelessComponent {
  @override
  Component build(BuildContext context) {
    return const Wrap([
      section(id: "mobile", [
        div(classes: "mobile", [
          Reveal([
            SectionTitle([Component.text("Also in your "), Shine("pocket.")]),
            p(classes: "intro", [
              Component.text(
                "Amped for Android, iPhone and iPad brings your skins with you, "
                "with a player, equalizer and playlist made for touch.",
              ),
            ]),
            MusicNoteList([
              Component.text(
                "The music on your device, next to Plex, Jellyfin, Subsonic, "
                "SoundCloud, Audiobookshelf and podcasts.",
              ),

              Component.text(
                "Windows you can move, resize and shade, with the Media Library "
                "among them.",
              ),

              Component.text(
                "Classic and BAMP skins, with the same player, equalizer and "
                "playlist as on computers, and the same media controls and cover art.",
              ),
            ]),
          ]),

          div(classes: "phones", [
            MobileScreenshot(
              "phone-classic",
              "Amped playing on an iPhone: the player, equalizer and playlist "
                  "stacked in its classic skin",
              height: 1311,
              delayMs: 240,
            ),
            MobileScreenshot(
              "phone-android",
              "Amped playing on an Android phone, wearing a silver and blue skin",
              height: 1342,
              delayMs: 420,
            ),
          ]),
        ]),
      ]),
    ]);
  }

  @css
  static List<StyleRule> get styles => [
    css(".mobile").styles(
      display: Display.grid,
      padding: Padding.only(top: 96.px, bottom: 0.px),
      alignItems: AlignItems.center,
      gridTemplate: const GridTemplate(
        columns: GridTracks([GridTrack(TrackSize.fr(1)), GridTrack(TrackSize.fr(1))]),
      ),
      gap: Gap.all(48.px),
    ),
    css(".mobile .intro").styles(
      color: AppColors.muted,
      fontSize: 1.1.rem,
    ),
    // Two phones, the second set a little lower.
    css(".phones").styles(
      display: Display.flex,
      justifyContent: JustifyContent.center,
      alignItems: AlignItems.start,
      gap: Gap.all(22.px),
    ),
    css(".phones .stage").styles(
      minWidth: Unit.zero,
      flex: Flex(grow: 0, shrink: 1, basis: 240.px),
      // The phones' frames are measured in the phone's width (cqw), to keep
      // their shape at every size. No typed `container-type`.
      raw: {"container-type": "inline-size"},
    ),
    css(".phones .stage:last-child").styles(margin: Margin.only(top: 48.px)),
    // The two float out of step.
    css(".phones .stage:last-child .player").styles(
      raw: {"animation-delay": "-3.5s"},
    ),
    css.media(MediaQuery.all(maxWidth: 480.px), [
      css(".phones").styles(gap: Gap.all(10.px)),
    ]),
    css.media(const MediaQuery.raw("(max-width: 860px)"), [
      css(".mobile").styles(
        padding: Padding.only(top: 64.px, bottom: 0.px),
        gridTemplate: const GridTemplate(
          columns: GridTracks([GridTrack(TrackSize.fr(1))]),
        ),
        textAlign: TextAlign.center,
      ),
    ]),
  ];
}

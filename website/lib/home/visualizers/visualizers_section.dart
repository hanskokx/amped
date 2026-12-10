import "package:amped_website/common/components/music_note_list.dart";
import "package:amped_website/common/components/note.dart";
import "package:amped_website/common/components/section_title.dart";
import "package:amped_website/common/components/shine.dart";
import "package:amped_website/common/styles/button.dart";
import "package:amped_website/common/styles/colors.dart";
import "package:amped_website/common/styles/columns.dart";
import "package:amped_website/common/styles/reveal.dart";
import "package:amped_website/common/styles/wrap.dart";
import "package:amped_website/home/visualizers/live_preset.dart";
import "package:jaspr/dom.dart";
import "package:jaspr/jaspr.dart";

/// The visualizations people can write, with the studio to write them in,
/// beside the start of one that comes with Amped.
class VisualizersSection extends StatelessComponent {
  const VisualizersSection({required this.studioPath, super.key});

  /// Where the visualizer studio is served.
  final String studioPath;

  @override
  Component build(BuildContext context) {
    return section(id: "visualizers", [
      Wrap([
        div(classes: "visualizers", [
          Reveal([
            const SectionTitle([Component.text("Make it "), Shine("move your way.")]),
            p(
              styles: Styles(color: AppColors.muted, fontSize: 1.1.rem),
              const [
                Component.text(
                  "Amped's visualizations are presets: short text files that say "
                  "what to draw. Amped does the drawing, on every system it runs on, "
                  "with nothing to compile.",
                ),
              ],
            ),
            const MusicNoteList([
              Component.text(
                "React to the waveform, the spectrum, the bass, mid and treble, "
                "and the beat.",
              ),
              Component.text(
                "Draw lines and dots, leave trails, warp the picture into "
                "tunnels and swirls, and color it with a palette.",
              ),
              Component.text(
                "Add your own sliders, switches, lists and colors, and choose "
                "how the song title looks.",
              ),
              Component.text(
                "Share the file. On computers, Amped imports and exports "
                "presets, and shows the line to fix in one with a mistake.",
              ),
            ]),
            Button.primary(
              styles: Styles(margin: Margin.only(top: 12.px)),
              [
                a(href: studioPath, target: Target.blank, const [Component.text("Open the Visualizer Studio")]),
              ],
            ),
            const Note(
              p([Component.text("The studio runs the same engine as Amped, right in your browser.")]),
            ),
          ]),
          const LivePreset(),
        ]),
      ]),
    ]);
  }

  @css
  static List<StyleRule> get styles => [
    css(".visualizers").styles(
      display: Display.grid,
      padding: Padding.symmetric(vertical: 72.px),
      alignItems: AlignItems.center,
      gridTemplate: Columns.equal(2),
      gap: Gap.all(48.px),
    ),
    css.media(const MediaQuery.raw("(max-width: 860px)"), [
      css(".visualizers").styles(
        padding: Padding.symmetric(vertical: 48.px),
        gridTemplate: Columns.shrinkable,
        gap: Gap.all(28.px),
        textAlign: TextAlign.center,
      ),
    ]),
  ];
}

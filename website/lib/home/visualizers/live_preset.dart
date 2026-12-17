import "package:amped_preset/amped_preset.dart";
import "package:amped_website/common/styles/colors.dart";
import "package:amped_website/common/styles/reveal.dart";
import "package:amped_website/home/visualizers/preset_preview.dart";
import "package:amped_website/repository.dart";
import "package:jaspr/dom.dart";
import "package:jaspr/jaspr.dart";

/// One of Amped's own presets, running.
class LivePreset extends StatelessComponent {
  const LivePreset({super.key});

  @override
  Component build(BuildContext context) {
    final source = repositoryFile(
      "packages/core/amped_preset/assets/visualizers/shapeshifter.ampvis",
    ).replaceAll("\r\n", "\n");
    final name = Preset.parse(source).name;
    return Reveal(
      tag: "figure",
      classes: "live-preset",
      delayMs: 240,
      [
        PresetPreview(source: source, name: name),
        figcaption(
          styles: Styles(
            margin: Margin.only(top: 10.px),
            color: AppColors.muted,
            textAlign: TextAlign.center,
            fontSize: 0.9.rem,
          ),
          [
            // Which one shows depends on the visitor's motion setting, which
            // only the browser knows.
            span(classes: "caption-live", [Component.text("$name, one of Amped's own presets, running live.")]),
            span(classes: "caption-still", [
              Component.text("$name, one of Amped's own presets, shown as a single frame."),
            ]),
          ],
        ),
      ],
    );
  }

  @css
  static List<StyleRule> get styles => [
    css(".live-preset").styles(minWidth: Unit.zero, margin: Spacing.zero),
    css(".caption-still").styles(display: Display.none),
    css.media(const MediaQuery.raw("(prefers-reduced-motion: reduce)"), [
      css(".caption-live").styles(display: Display.none),
      css(".caption-still").styles(display: Display.inline),
    ]),
    // Beside the text, the picture is as tall as the text is.
    css.media(const MediaQuery.raw("(min-width: 861px)"), [
      css(".live-preset").styles(
        display: Display.flex,
        flexDirection: FlexDirection.column,
        alignSelf: AlignSelf.stretch,
      ),
      css(".live-preset .preset-stage").styles(
        height: Unit.auto,
        minHeight: 240.px,
        aspectRatio: const AspectRatio.autoOrRatio(1),
        flex: const Flex(grow: 1, shrink: 1, basis: Unit.zero),
      ),
    ]),
  ];
}

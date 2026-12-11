import "package:amped_website/common/styles/reveal.dart";
import "package:jaspr/dom.dart";
import "package:jaspr/jaspr.dart";

/// A phone with Amped playing: frames recorded on the phone itself. Like
/// the desktop's players it floats and leans toward the pointer, and
/// visitors who ask for less motion get one still frame.
class MobileScreenshot extends StatelessComponent {
  final String name;
  final String description;
  final int height;

  /// How long after it scrolls into view the phone starts to reveal.
  final int delayMs;

  const MobileScreenshot(
    this.name,
    this.description, {
    required this.height,
    this.delayMs = 120,
    super.key,
  });

  @override
  Component build(BuildContext context) {
    // The phone's stage reveals itself, rather than sitting in a wrapper,
    // so `.phones .stage` keeps matching it.
    return Reveal(
      classes: "stage",
      attributes: const {"data-tilt": ""},
      delayMs: delayMs,
      [
        div(classes: "tilt", [
          div(classes: "player phone", [
            Component.element(
              tag: "picture",
              children: [
                source(
                  attributes: {
                    "srcset": "images/$name.webp",
                    "type": "image/webp",
                    "media": "(prefers-reduced-motion: no-preference)",
                  },
                ),
                img(
                  src: "images/$name.png",
                  alt: description,
                  width: 603,
                  height: height,
                  attributes: const {"loading": "lazy"},
                ),
              ],
            ),
          ]),
        ]),
      ],
    );
  }

  /// The phone's frame. Its corners follow the screen's, a bezel's width
  /// outside: an iPhone's screen is rounder than this one, an Android phone's
  /// less so. No typed custom properties.
  @css
  static List<StyleRule> get styles => [
    css(".phone").styles(
      padding: const Padding.all(Unit.variable("--bezel")),
      border: Border.all(color: const Color.rgba(255, 255, 255, 0.18), width: 1.px),
      radius: const BorderRadius.circular(Unit.expression("calc(var(--screen) + var(--bezel) + 1px)")),
      shadow: BoxShadow(
        color: const Color.rgba(0, 0, 0, 0.6),
        offsetX: Unit.zero,
        offsetY: 30.px,
        blur: 60.px,
      ),
      backgroundColor: const Color.rgb(5, 3, 8),
      raw: {"--screen": "13.5cqw", "--bezel": "2.9cqw"},
    ),
    css(".phones .stage:last-child .phone").styles(raw: {"--screen": "9cqw"}),
    css(".player.phone img").styles(
      display: Display.block,
      radius: const BorderRadius.circular(Unit.variable("--screen")),
      // A photograph of a screen, scaled down: unlike the skins, smoothed.
      raw: {"image-rendering": "auto"},
    ),
  ];
}

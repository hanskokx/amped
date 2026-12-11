import "package:jaspr/dom.dart";
import "package:jaspr/jaspr.dart";

/// Amped Modern playing: frames recorded from the app's own skin engine.
/// Visitors who ask for less motion get one still frame.
///
/// The `stage`, `tilt` and `player` classes are shared with the hero's player
/// and the phones, whose styles are `Player`'s.
class ModernPlayer extends StatelessComponent {
  const ModernPlayer({super.key});

  @override
  Component build(BuildContext context) {
    return div(
      classes: "stage",
      styles: Styles(maxWidth: 480.px),
      attributes: const {"data-tilt": ""},
      const [
        div(classes: "tilt", [
          div(classes: "player", [
            Component.element(
              tag: "picture",
              children: [
                source(
                  attributes: {
                    "srcset": "images/modern.webp",
                    "type": "image/webp",
                    "media": "(prefers-reduced-motion: no-preference)",
                  },
                ),
                img(
                  src: "images/modern.png",
                  alt: "The Amped Modern skin, with its player and playlist windows",
                  width: 1062,
                  height: 1134,
                ),
              ],
            ),
          ]),
        ]),
      ],
    );
  }
}

import 'package:amped_website/common/styles/reveal.dart';
import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';

/// A phone with Amped playing: frames recorded on the phone itself. Like
/// the desktop's players it floats and leans toward the pointer, and
/// visitors who ask for less motion get one still frame.
class MobileScreenshot extends StatelessComponent {
  final String name;
  final String description;
  final int height;

  /// How long after it scrolls into view the phone starts to reveal.
  final int delayMs;

  MobileScreenshot(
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
      classes: 'stage',
      attributes: {'data-tilt': ''},
      delayMs: delayMs,
      [
        div(classes: 'tilt', [
          div(classes: 'player phone', [
            Component.element(
              tag: 'picture',
              children: [
                source(
                  attributes: {
                    'srcset': 'images/$name.webp',
                    'type': 'image/webp',
                    'media': '(prefers-reduced-motion: no-preference)',
                  },
                ),
                img(
                  src: 'images/$name.png',
                  alt: description,
                  width: 603,
                  height: height,
                  attributes: {'loading': 'lazy'},
                ),
              ],
            ),
          ]),
        ]),
      ],
    );
  }
}

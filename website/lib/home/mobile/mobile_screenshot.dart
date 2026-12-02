import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';

/// A phone with Amped playing: frames recorded on the phone itself. Like
/// the desktop's players it floats and leans toward the pointer, and
/// visitors who ask for less motion get one still frame.
class MobileScreenshot extends StatelessComponent {
  final String name;
  final String description;
  final int height;

  MobileScreenshot(
    this.name,
    this.description, {
    required this.height,
    super.key,
  });

  @override
  Component build(BuildContext context) {
    return div(
      classes: 'stage',
      attributes: {'data-tilt': ''},
      [
        div(classes: 'tilt', [
          div(classes: 'player phone', [
            Component.element(
              tag: 'picture',
              children: [
                Component.element(
                  tag: 'source',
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

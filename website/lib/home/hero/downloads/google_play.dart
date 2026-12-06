import 'package:amped_website/common/links.dart';
import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';

class GooglePlay extends StatelessComponent {
  const GooglePlay({super.key});

  @override
  Component build(BuildContext context) {
    return a(href: Links.googlePlay, [
      div(
        styles: Styles(
          height: 48.px,
          boxSizing: BoxSizing.borderBox,
        ),
        [
          img(
            styles: Styles(
              display: Display.inlineBlock,
              width: Unit.auto,
              height: 100.percent,
            ),
            src: '/images/google-play-badge.svg',
            alt: 'Google Play logo',
          ),
        ],
      ),
    ]);
  }
}

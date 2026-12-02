import 'package:amped_website/common/shine.dart';
import 'package:amped_website/home/mobile/mobile_screenshot.dart';
import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';

class Mobile extends StatelessComponent {
  @override
  Component build(BuildContext context) {
    return section(id: 'mobile', classes: 'wrap', [
      div(classes: 'mobile', [
        div(classes: 'reveal', [
          h2([Component.text('Also in your '), Shine('pocket.')]),
          p(classes: 'intro', [
            Component.text(
              'Amped for Android, iPhone and iPad brings your skins with you, '
              'with a player, equalizer and playlist made for touch.',
            ),
          ]),
          ul(classes: 'ticks', [
            li([
              Component.text(
                'The music on your device, next to Plex, Jellyfin, Subsonic, '
                'SoundCloud, Audiobookshelf and podcasts.',
              ),
            ]),
            li([
              Component.text(
                'Windows you can move, resize and shade, with the Media Library '
                'among them.',
              ),
            ]),
            li([
              Component.text(
                'Classic and BAMP skins, with the same player, equalizer and '
                'playlist as on computers, and the same media controls and cover art.',
              ),
            ]),
          ]),
        ]),
        div(classes: 'phones reveal', [
          MobileScreenshot(
            'phone-classic',
            'Amped playing on an iPhone: the player, equalizer and playlist '
                'stacked in its classic skin',
            height: 1311,
          ),
          MobileScreenshot(
            'phone-android',
            'Amped playing on an Android phone, wearing a silver and blue skin',
            height: 1342,
          ),
        ]),
      ]),
    ]);
  }
}

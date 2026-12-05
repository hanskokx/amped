import 'package:amped_preset/amped_preset.dart';
import 'package:amped_website/common/components/music_note_list.dart';
import 'package:amped_website/common/components/shine.dart';
import 'package:amped_website/common/links.dart';
import 'package:amped_website/common/styles/button.dart';
import 'package:amped_website/common/styles/colors.dart';
import 'package:amped_website/home/hero/hero.dart';
import 'package:amped_website/home/mobile/mobile.dart';
import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';

import 'legal.dart';
import 'repository.dart';
import 'studio/page.dart';

/// The Amped website: the landing page, the visualizer studio, or one of the
/// legal pages.
class App extends StatelessComponent {
  const App({super.key});

  /// The legal pages, by the path each is served at.
  static const Map<String, LegalPage> legalPages = {
    '/privacy': LegalPage.privacy,
    '/terms': LegalPage.terms,
  };

  /// Where the visualizer studio is served.
  static const String studioPath = '/studio';

  static const List<String> _mediaSources = [
    'Local files',
    'Plex',
    'Jellyfin',
    'Subsonic',
    'Navidrome',
    'SoundCloud',
    'Audiobookshelf',
    'Podcasts',
    'SMB & WebDAV',
    'Internet streams',
  ];

  static const List<(String, String)> _features = [
    (
      'Every source',
      'Your files, your servers, your podcasts and your radio streams, '
          'all in one player.',
    ),
    (
      'Equalizer and visuals',
      'An equalizer with volume and balance, and visualizations you can '
          'write yourself and share as small preset files.',
    ),
    (
      'Network shares',
      'On computers, play straight from SMB and WebDAV shares. Logins are '
          'kept in your system\'s secure storage.',
    ),
    (
      'Video too',
      'On computers, MKV, MP4, WebM, AVI and more play in their own video '
          'window.',
    ),
    (
      'Tags',
      'Read and write tags, from ID3 and Vorbis comments to APEv2.',
    ),
    (
      'At home everywhere',
      'Built with Flutter for computers, phones and tablets. On computers, '
          'your file manager shows what each skin looks like.',
    ),
  ];

  /// The skin families Amped wears: name, where each comes from, and a link
  /// to find out more or get skins.
  static const List<(String, String, String, String)> _skinFormats = [
    (
      'Classic',
      'The skins of the desktop player that defined the late 1990s. People '
          'have made tens of thousands of them, and Amped draws them pixel for '
          'pixel, so your old favorites look the way you remember.',
      'Browse classic skins',
      'https://skins.webamp.org/',
    ),
    (
      'Modern (Wasabi)',
      'That player\'s next generation brought Wasabi: free-form skins with '
          'sliding drawers, color themes and animation. Amped runs their '
          'scripts, so they behave as their authors meant them to. ClassicPro '
          'skins work too. Desktop only: macOS, Windows and Linux.',
      'Browse modern skins',
      'https://winampheritage.com/skins',
    ),
    (
      'Audacious',
      'Audacious is a free, open source audio player, long a favorite on '
          'Linux, with a collection of skins of its own. Amped wears them, so '
          'they can come with you to macOS and Windows too. Desktop only: '
          'macOS, Windows and Linux.',
      'Browse Audacious skins',
      'https://www.gnome-look.org/browse?cat=129&ord=rating',
    ),
    (
      'BAMP',
      'BAMP is a newer, open source way to make classic skins, with artwork '
          'layered the way the finished player looks, ready for your favorite '
          'image editor. Amped loads BAMP skins as they are, so there\'s no '
          'converting them yourself.',
      'Visit bamp.skin',
      'https://bamp.skin/',
    ),
  ];

  static const List<String> _formats = [
    'MP3',
    'FLAC',
    'Ogg Vorbis',
    'Opus',
    'WAV',
    'Speex',
    'Ogg FLAC',
    'Monkey\'s Audio',
    'Musepack',
    'WavPack',
    'TTA',
    'TAK',
    'OptimFROG',
    'M3U',
    'PLS',
  ];

  @override
  Component build(BuildContext context) {
    final String path = Uri.parse(context.url).path;
    final String route = path.startsWith('/') ? path : '/$path';
    final LegalPage? legal = legalPages[route];
    final bool studio = route == studioPath || route == '$studioPath/';
    return div([
      if (!studio) div(classes: 'glow', []),
      _header(home: legal == null && !studio),
      if (studio) const StudioPage() else if (legal != null) legal else ..._home(),
      footer([
        Component.text('©${DateTime.now().year} Amped.'),
        if (legal == null && !studio)
          span([Component.text('Google Play and the Google Play logo are trademarks of Google LLC.')]),
        a(href: Links.repository, target: Target.blank, [Component.text('Source')]),
        a(href: '${Links.repository}/issues', target: Target.blank, [Component.text('Report a bug')]),
        a(href: '/privacy', [Component.text('Privacy')]),
        a(href: '/terms', [Component.text('Terms')]),
      ]),
    ]);
  }

  static Component _header({required bool home}) {
    // From another page, the section links go back to the homepage.
    final base = home ? '' : '/';
    return header(classes: 'wrap top', [
      a(classes: 'brand', href: '/', [
        img(src: 'images/amped.png', alt: '', width: 36, height: 36),
        Component.text('Amped'),
      ]),
      nav([
        a(href: '$base#mobile', [Component.text('Mobile')]),
        a(href: '$base#skins', [Component.text('Skins')]),
        a(href: '$base#features', [Component.text('Features')]),
        a(href: studioPath, [Component.text('Studio')]),
        a(href: Links.repository, target: Target.blank, [Component.text('GitHub')]),
      ]),
    ]);
  }

  /// Everything on the landing page between the top bar and the footer.
  static List<Component> _home() => [
    Hero(),
    div(classes: 'ticker', [
      ul([
        for (final String s in _mediaSources) li([Component.text(s)]),
        // Seen only by the scrolling ticker, which needs it to loop.
        for (final String s in _mediaSources)
          li(
            classes: 'copy',
            attributes: {'aria-hidden': 'true'},
            [Component.text(s)],
          ),
      ]),
    ]),
    Mobile(),
    section(id: 'skins', classes: 'wrap', [
      div(classes: 'skins', [
        div(classes: 'reveal', [
          h2([Component.text('Wear any '), Shine('skin.')]),
          p([
            Component.text(
              'Bring the skins you already love, from four families. Amped '
              'ships with a classic and a modern one to get you started.',
            ),
          ]),
          p(classes: 'note', [
            Component.text('Phones and tablets wear classic and BAMP skins.'),
          ]),
        ]),
        div(classes: 'reveal', [_modernPlayer()]),
      ]),
      div(classes: 'skin-formats', [
        for (final f in _skinFormats)
          div(classes: 'feature reveal', [
            h3([Component.text(f.$1)]),
            p([Component.text(f.$2)]),
            a(href: f.$4, target: Target.blank, classes: 'more', [Component.text(f.$3)]),
          ]),
      ]),
      div(classes: 'make-your-own reveal', [
        div([
          h3([Component.text('Make your own.')]),
          p([
            Component.text(
              'Your artwork doesn\'t have to be .bmp anymore. Draw a '
              'classic-style skin in PNG, JPG or GIF: keep the classic file '
              'names and change the extension, so main.png stands in for '
              'main.bmp.',
            ),
          ]),
          a(
            href: 'https://winampskins.neocities.org/',
            target: Target.blank,
            classes: 'more',
            [Component.text('Read the classic skin tutorial')],
          ),
        ]),
        _chips(['.png', '.jpg', '.jpeg', '.gif', '.bmp']),
      ]),
    ]),
    section(id: 'radio', classes: 'wrap', [
      div(classes: 'radio reveal', [
        div([
          h2([Component.text('Tune in to '), Shine('internet radio.')]),
          p([
            Component.text(
              'Amped plays streaming playlists. Add a station\'s .pls, .m3u '
              'or .m3u8 link and it plays the stream inside. SHOUTcast and '
              'Icecast stations that send song titles show you what\'s on '
              'right now.',
            ),
          ]),
          _chips(['.pls', '.m3u', '.m3u8']),
          Button.primary(
            [
              a(href: 'https://directory.shoutcast.com/', styles: Styles(color: AppColors.text), target: Target.blank, [
                Component.text('Find stations on SHOUTcast'),
              ]),
            ],
          ),
        ]),
        // A station on the air, for decoration.
        div(
          classes: 'on-air',
          attributes: {'aria-hidden': 'true'},
          [
            for (var i = 0; i < 3; i++) Component.element(tag: 'i'),
            span([Component.text('ON AIR')]),
          ],
        ),
      ]),
    ]),
    section(id: 'features', classes: 'wrap', [
      h2(classes: 'reveal', [
        Shine('Plays'),
        Component.text(' what you have.'),
      ]),
      div(classes: 'features', [
        for (final (String title, String description) f in _features)
          div(classes: 'feature reveal', [
            div(
              classes: 'bars',
              attributes: {'aria-hidden': 'true'},
              [
                for (var i = 0; i < 4; i++) Component.element(tag: 'i'),
              ],
            ),
            h3([Component.text(f.$1)]),
            p([Component.text(f.$2)]),
          ]),
      ]),
    ]),
    _visualizers(),
    section(classes: 'wrap formats reveal', [
      h2([Component.text('Nearly every '), Shine('format.')]),
      _chips(_formats),
      p(classes: 'note', [
        Component.text(
          'Phones and tablets play MP3, FLAC, Ogg Vorbis, Opus, WAV and '
          'AAC (M4A and M4B) files.',
        ),
      ]),
    ]),
    section(classes: 'wrap closing reveal', [
      h2([Shine('Ready'), Component.text(' when you are.')]),
      Button.primary(
        [
          a(href: Links.releases, styles: Styles(color: AppColors.text), target: Target.blank, [
            Component.text('Get Amped'),
          ]),
        ],
      ),
    ]),
    // download.js opens the one that fits the download.
    _installHelp(
      'macos',
      title: 'Opening Amped on macOS',
      why:
          'Amped isn\'t signed with an Apple developer certificate, so macOS '
          'stops it the first time you open it.',
      steps: [
        [_text('Open the downloaded disk image and drag Amped to Applications.')],
        [
          _text('Open Amped. When macOS says it can\'t verify it, click '),
          _name('Done'),
          _text('.'),
        ],
        [
          _text('Open '),
          _name('System Settings'),
          _text(', click '),
          _name('Privacy & Security'),
          _text(' and scroll down to '),
          _name('Security'),
          _text('.'),
        ],
        [
          _text('Click '),
          _name('Open Anyway'),
          _text(
            '. The button is there for about an hour after you try to open '
            'Amped.',
          ),
        ],
        [
          _text('Click '),
          _name('Open'),
          _text(', and enter your password if you\'re asked for it.'),
        ],
      ],
      after: 'After that, Amped opens like any other app.',
      more: a(
        href: 'https://support.apple.com/en-us/102445',
        target: Target.blank,
        classes: 'more',
        [Component.text('Apple\'s instructions')],
      ),
    ),
    _installHelp(
      'windows',
      title: 'Installing Amped on Windows',
      why:
          'Amped\'s installer isn\'t code signed, so Microsoft Defender '
          'SmartScreen may warn you about it.',
      steps: [
        [_text('If your browser warns about the download, choose to keep it.')],
        [_text('Open the setup file you downloaded.')],
        [
          _text('When you see '),
          _name('Windows protected your PC'),
          _text(', click '),
          _name('More info'),
          _text('.'),
        ],
        [
          _text('Click '),
          _name('Run anyway'),
          _text(', then follow the installer.'),
        ],
      ],
    ),
    _installHelp(
      'android',
      title: 'Installing the Amped APK on Android',
      why:
          'Google Play is the simplest way to get Amped. If you install the '
          'APK file from GitHub instead, Android asks you to allow that '
          'first.',
      steps: [
        [_text('Download the APK on your phone or tablet and open it.')],
        [
          _text('If Android says it can\'t install unknown apps, tap '),
          _name('Settings'),
          _text(' and allow your browser or file app to install them.'),
        ],
        [
          _text('Tap '),
          _name('Install'),
          _text(
            '. If Google Play Protect asks about the app, you can choose '
            'to install it anyway.',
          ),
        ],
      ],
      after:
          'To update, install the newer APK over the old one. Your settings '
          'stay.',
    ),
    _installHelp(
      'ios',
      title: 'Sideloading Amped on iPhone and iPad',
      why:
          'Amped isn\'t in the App Store. The download is an unsigned IPA '
          'file, which a sideloading tool signs with your own Apple account. '
          'You need a computer to set it up.',
      steps: [
        [
          _text('On your computer, set up a sideloading tool such as '),
          a(href: 'https://altstore.io/', target: Target.blank, [Component.text('AltStore')]),
          _text(' or '),
          a(href: 'https://sideloadly.io/', target: Target.blank, [Component.text('Sideloadly')]),
          _text('.'),
        ],
        [
          _text(
            'Download the IPA file, and use the tool to install it on your '
            'iPhone or iPad.',
          ),
        ],
        [
          _text('If your device asks for it, turn on '),
          _name('Developer Mode'),
          _text(' in '),
          _name('Settings'),
          _text(' under '),
          _name('Privacy & Security'),
          _text('.'),
        ],
        [
          _text(
            'If iOS says the developer isn\'t trusted, trust your Apple '
            'account in ',
          ),
          _name('Settings'),
          _text(' under '),
          _name('General'),
          _text(' and '),
          _name('VPN & Device Management'),
          _text('.'),
        ],
      ],
      after:
          'With a free Apple account, the app stops opening after 7 days '
          'until the tool signs it again. These tools aren\'t ours, and '
          'their own instructions are the ones to follow.',
    ),
  ];

  /// One mobile download. The button leads to the releases until download.js
  /// points it at the file, or says that no release has one yet.
  static Component _store(String system, String name, String how) => div(classes: 'store', [
    h3([Component.text(name)]),
    p([Component.text(how)]),
    div(
      attributes: {'data-download': system},
      [
        Button.primary(
          [
            a(href: Links.releases, styles: Styles(color: AppColors.text), target: Target.blank, [
              Component.text('See releases'),
            ]),
          ],
        ),
      ],
    ),
    button(
      classes: 'how',
      attributes: {'type': 'button', 'data-help': system},
      [Component.text('How to install')],
    ),
  ]);

  /// Android comes from Google Play, or as the APK on GitHub. download.js
  /// points the second link at the file, and copies the badge to the top of
  /// the page. The badge is Google's own artwork, used as it is.
  static Component _androidStore() => div(classes: 'store', [
    h3([Component.text('Android')]),
    p([Component.text('From Google Play, or install the APK yourself.')]),
    a(
      classes: 'play-badge',
      href: Links.googlePlay,
      attributes: {'data-play': '', 'target': '_blank', 'rel': 'noopener'},
      [img(src: '/images/google-play-badge.svg', alt: 'Get it on Google Play', width: 162, height: 48)],
    ),
    div(
      attributes: {'data-download': 'android'},
      [
        a(href: Links.releases, target: Target.blank, classes: 'how', [Component.text('APK from GitHub')]),
      ],
    ),
    button(
      classes: 'how',
      attributes: {'type': 'button', 'data-help': 'android'},
      [Component.text('How to install the APK')],
    ),
  ]);

  /// A phone with Amped playing: frames recorded on the phone itself. Like
  /// the desktop's players it floats and leans toward the pointer, and
  /// visitors who ask for less motion get one still frame.
  static Component _phone(
    String name,
    String description, {
    required int height,
  }) => div(
    classes: 'stage',
    attributes: {'data-tilt': ''},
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

  /// The visualizations people can write, with the studio to write them in,
  /// beside the start of one that comes with Amped.
  static Component _visualizers() => section(id: 'visualizers', classes: 'wrap', [
    div(classes: 'visualizers', [
      div(classes: 'reveal', [
        h2([Component.text('Make it '), Shine('move your way.')]),
        p(classes: 'intro', [
          Component.text(
            'Amped\'s visualizations are presets: short text files that say '
            'what to draw. Amped does the drawing, on every system it runs on, '
            'with nothing to compile.',
          ),
        ]),
        MusicNoteList([
          Component.text(
            'React to the waveform, the spectrum, the bass, mid and treble, '
            'and the beat.',
          ),
          Component.text(
            'Draw lines and dots, leave trails, warp the picture into '
            'tunnels and swirls, and color it with a palette.',
          ),
          Component.text(
            'Add your own sliders, switches, lists and colors, and choose '
            'how the song title looks.',
          ),
          Component.text(
            'Share the file. On computers, Amped imports and exports '
            'presets, and shows the line to fix in one with a mistake.',
          ),
        ]),
        a(classes: 'button', href: studioPath, [Component.text('Open the Visualizer Studio')]),
        p(classes: 'note', [
          Component.text(
            'The studio runs the same engine as Amped, right in your browser.',
          ),
        ]),
      ]),
      figure(
        classes: 'preset-code reveal',
        [
          pre([RawText(_sampleCode())]),
          figcaption(
            [Component.text('Pulse Ring, one of Amped\'s own presets: a ring that swells with the bass.')],
          ),
        ],
      ),
    ]),
  ]);

  /// The Pulse Ring preset as the app ships it, colored as the studio does.
  static String _sampleCode() {
    final source = repositoryFile('assets/visualizers/pulse_ring.ampvis').replaceAll('\r\n', '\n').trimRight();
    String escape(String text) => text.replaceAll('&', '&amp;').replaceAll('<', '&lt;').replaceAll('>', '&gt;');
    final out = StringBuffer();
    var at = 0;
    for (final span in highlightPreset(source)) {
      out
        ..write(escape(source.substring(at, span.start)))
        ..write('<span class="t-${span.kind.name}">')
        ..write(escape(source.substring(span.start, span.end)))
        ..write('</span>');
      at = span.end;
    }
    out.write(escape(source.substring(at)));
    return keepLines('$out');
  }

  /// The steps for getting past a system's warning about an unsigned app, in
  /// a dialog that stays closed until a download opens it.
  static Component _installHelp(
    String system, {
    required String title,
    required String why,
    required List<List<Component>> steps,
    String? after,
    Component? more,
  }) => dialog(
    id: 'help-$system',
    classes: 'install-help',
    attributes: {'aria-labelledby': 'help-$system-title'},
    [
      // Padded inside, so that only a click outside lands on the dialog.
      div([
        h2(id: 'help-$system-title', [Component.text(title)]),
        p([Component.text(why)]),
        ol([for (final step in steps) li(step)]),
        if (after != null) p([Component.text(after)]),
        p(classes: 'caution', [
          Component.text(
            'Only do this for a copy you downloaded from this site or from '
            'Amped\'s releases on GitHub.',
          ),
        ]),
        ?more,
        form(
          attributes: {'method': 'dialog'},
          [
            button(
              classes: 'button',
              [Component.text('Got it')],
            ),
          ],
        ),
      ]),
    ],
  );

  static Component _text(String words) => Component.text(words);

  /// The name of a button, menu or message, as the system shows it.
  static Component _name(String words) => strong([Component.text(words)]);

  static Component _chips(List<String> labels) => ul(classes: 'chips', [
    for (final label in labels) li([Component.text(label)]),
  ]);

  /// Amped Modern playing: frames recorded from the app's own skin engine.
  /// Visitors who ask for less motion get one still frame.
  static Component _modernPlayer() => div(
    classes: 'stage',
    attributes: {'data-tilt': ''},
    [
      div(classes: 'tilt', [
        div(classes: 'player', [
          Component.element(
            tag: 'picture',
            children: [
              source(
                attributes: {
                  'srcset': 'images/modern.webp',
                  'type': 'image/webp',
                  'media': '(prefers-reduced-motion: no-preference)',
                },
              ),
              img(
                src: 'images/modern.png',
                alt:
                    'The Amped Modern skin, with its player and playlist '
                    'windows',
                width: 1062,
                height: 1134,
              ),
            ],
          ),
        ]),
      ]),
    ],
  );

  @css
  static List<StyleRule> get styleRules => [
    css('ol li').styles(
      color: AppColors.text,
      fontWeight: FontWeight.normal,
    ),
    css('ol li::marker').styles(
      color: AppColors.accentSoft,
      fontWeight: FontWeight.w700,
    ),
  ];
}

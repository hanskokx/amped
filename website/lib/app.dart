import 'package:amped_preset/amped_preset.dart';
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
  static const legalPages = {
    '/privacy': LegalPage.privacy,
    '/terms': LegalPage.terms,
  };

  /// Where the visualizer studio is served.
  static const studioPath = '/studio';

  static const _repository = 'https://github.com/hanskokx/amped';
  static const _releases = '$_repository/releases/latest';
  static const _googlePlay = 'https://play.google.com/store/apps/details?id=com.ampedplayer.amped';

  static const _sources = [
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

  static const _features = [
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
  static const _skinFormats = [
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

  static const _formats = [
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
    final path = Uri.parse(context.url).path;
    final route = path.startsWith('/') ? path : '/$path';
    final legal = legalPages[route];
    final studio = route == studioPath || route == '$studioPath/';
    return div([
      if (!studio) div(classes: 'glow', []),
      _header(home: legal == null && !studio),
      if (studio) const StudioPage() else if (legal != null) legal else ..._home(),
      footer([
        Component.text('© Amped'),
        if (legal == null && !studio) span([Component.text('Google Play and the Google Play logo are trademarks of Google LLC.')]),
        _external(_repository, 'Source'),
        _external('$_repository/issues', 'Report a bug'),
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
        _external(_repository, 'GitHub'),
      ]),
    ]);
  }

  /// Everything on the landing page between the top bar and the footer.
  static List<Component> _home() => [
      section(classes: 'wrap hero', [
        div([
          h1([
            Component.text('Crank '),
            _shine('it up.'),
          ]),
          p(classes: 'lead', [
            Component.text(
              'A music player for your computer, phone and tablet that plays '
              'from anywhere and wears any skin.',
            ),
          ]),
          _platforms(),
          // download.js swaps this for the installers that fit the visitor's OS.
          div(id: 'download', [
            _external(_releases, 'Download', classes: 'button'),
            p(classes: 'meta', [_external(_releases, 'All downloads')]),
          ]),
        ]),
        _player(
          'classic',
          'Amped\'s classic skin, with its player, equalizer and playlist '
              'windows',
          width: 1100,
          height: 1856,
          skinWidth: 275,
        ),
      ]),
      div(classes: 'ticker', [
        ul([
          for (final s in _sources) li([Component.text(s)]),
          // Seen only by the scrolling ticker, which needs it to loop.
          for (final s in _sources)
            li(
              classes: 'copy',
              attributes: {'aria-hidden': 'true'},
              [Component.text(s)],
            ),
        ]),
      ]),
      _mobile(),
      section(id: 'skins', classes: 'wrap', [
        div(classes: 'skins', [
          div(classes: 'reveal', [
            h2([Component.text('Wear any '), _shine('skin.')]),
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
              _external(f.$4, f.$3, classes: 'more'),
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
            _external(
              'https://winampskins.neocities.org/',
              'Read the classic skin tutorial',
              classes: 'more',
            ),
          ]),
          _chips(['.png', '.jpg', '.jpeg', '.gif', '.bmp']),
        ]),
      ]),
      section(id: 'radio', classes: 'wrap', [
        div(classes: 'radio reveal', [
          div([
            h2([Component.text('Tune in to '), _shine('internet radio.')]),
            p([
              Component.text(
                'Amped plays streaming playlists. Add a station\'s .pls, .m3u '
                'or .m3u8 link and it plays the stream inside. SHOUTcast and '
                'Icecast stations that send song titles show you what\'s on '
                'right now.',
              ),
            ]),
            _chips(['.pls', '.m3u', '.m3u8']),
            _external(
              'https://directory.shoutcast.com/',
              'Find stations on SHOUTcast',
              classes: 'button',
            ),
          ]),
          // A station on the air, for decoration.
          div(classes: 'on-air', attributes: {'aria-hidden': 'true'}, [
            for (var i = 0; i < 3; i++) Component.element(tag: 'i'),
            span([Component.text('ON AIR')]),
          ]),
        ]),
      ]),
      section(id: 'features', classes: 'wrap', [
        h2(classes: 'reveal', [
          _shine('Plays'),
          Component.text(' what you have.'),
        ]),
        div(classes: 'features', [
          for (final f in _features)
            div(classes: 'feature reveal', [
              div(classes: 'bars', attributes: {'aria-hidden': 'true'}, [
                for (var i = 0; i < 4; i++) Component.element(tag: 'i'),
              ]),
              h3([Component.text(f.$1)]),
              p([Component.text(f.$2)]),
            ]),
        ]),
      ]),
      _visualizers(),
      section(classes: 'wrap formats reveal', [
        h2([Component.text('Nearly every '), _shine('format.')]),
        _chips(_formats),
        p(classes: 'note', [
          Component.text(
            'Phones and tablets play MP3, FLAC, Ogg Vorbis, Opus, WAV and '
            'AAC (M4A and M4B) files.',
          ),
        ]),
      ]),
      section(classes: 'wrap closing reveal', [
        h2([_shine('Ready'), Component.text(' when you are.')]),
        _external(_releases, 'Get Amped', classes: 'button'),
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
        more: _external(
          'https://support.apple.com/en-us/102445',
          'Apple\'s instructions',
          classes: 'more',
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
            _external('https://altstore.io/', 'AltStore'),
            _text(' or '),
            _external('https://sideloadly.io/', 'Sideloadly'),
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

  /// The systems Amped runs on. download.js marks the visitor's.
  static Component _platforms() => ul(classes: 'platforms', [
    for (final (system, name) in const [
      ('macos', 'macOS'),
      ('windows', 'Windows'),
      ('linux', 'Linux'),
      ('android', 'Android'),
      ('ios', 'iPhone & iPad'),
    ])
      li(attributes: {'data-system': system}, [Component.text(name)]),
  ]);

  /// Amped on phones and tablets: pictures of it, and where to get it.
  static Component _mobile() => section(id: 'mobile', classes: 'wrap', [
    div(classes: 'mobile', [
      div(classes: 'reveal', [
        h2([Component.text('Now in your '), _shine('pocket.')]),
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
              'Music keeps playing in the background, with your system\'s '
              'media controls and cover art.',
            ),
          ]),
        ]),
        div(classes: 'stores', [
          _androidStore(),
          _store(
            'ios',
            'iPhone & iPad',
            'Unsigned IPA. Sideloading needs a computer.',
          ),
        ]),
      ]),
      div(classes: 'phones reveal', [
        _phone(
          'phone-classic',
          'Amped playing on an iPhone: the player, equalizer and playlist '
              'stacked in its classic skin',
          height: 1311,
        ),
        _phone(
          'phone-android',
          'Amped playing on an Android phone, wearing a silver and blue skin',
          height: 1342,
        ),
      ]),
    ]),
  ]);

  /// One mobile download. The button leads to the releases until download.js
  /// points it at the file, or says that no release has one yet.
  static Component _store(String system, String name, String how) =>
      div(classes: 'store', [
        h3([Component.text(name)]),
        p([Component.text(how)]),
        div(attributes: {'data-download': system}, [
          _external(_releases, 'See releases', classes: 'button'),
        ]),
        Component.element(
          tag: 'button',
          classes: 'how',
          attributes: {'type': 'button', 'data-help': system},
          children: [Component.text('How to install')],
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
      href: _googlePlay,
      attributes: {'data-play': '', 'target': '_blank', 'rel': 'noopener'},
      [img(src: '/images/google-play-badge.svg', alt: 'Get it on Google Play', width: 162, height: 48)],
    ),
    div(attributes: {'data-download': 'android'}, [
      _external(_releases, 'APK from GitHub', classes: 'how'),
    ]),
    Component.element(
      tag: 'button',
      classes: 'how',
      attributes: {'type': 'button', 'data-help': 'android'},
      children: [Component.text('How to install the APK')],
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

  /// The visualizations people can write, with the studio to write them in,
  /// beside the start of one that comes with Amped.
  static Component _visualizers() => section(id: 'visualizers', classes: 'wrap', [
    div(classes: 'visualizers', [
      div(classes: 'reveal', [
        h2([Component.text('Make it '), _shine('move your way.')]),
        p(classes: 'intro', [
          Component.text(
            'Amped\'s visualizations are presets: short text files that say '
            'what to draw. Amped does the drawing, on every system it runs on, '
            'with nothing to compile.',
          ),
        ]),
        ul(classes: 'ticks', [
          li([
            Component.text(
              'React to the waveform, the spectrum, the bass, mid and treble, '
              'and the beat.',
            ),
          ]),
          li([
            Component.text(
              'Draw lines and dots, leave trails, warp the picture into '
              'tunnels and swirls, and color it with a palette.',
            ),
          ]),
          li([
            Component.text(
              'Add your own sliders, switches, lists and colors, and choose '
              'how the song title looks.',
            ),
          ]),
          li([
            Component.text(
              'Share the file. On computers, Amped imports and exports '
              'presets, and shows the line to fix in one with a mistake.',
            ),
          ]),
        ]),
        a(classes: 'button', href: studioPath, [Component.text('Open the Visualizer Studio')]),
        p(classes: 'note', [
          Component.text(
            'The studio runs the same engine as Amped, right in your browser. '
            'Preset files are new, and come to the app with its next release.',
          ),
        ]),
      ]),
      Component.element(
        tag: 'figure',
        classes: 'preset-code reveal',
        children: [
          Component.element(tag: 'pre', children: [RawText(_sampleCode())]),
          Component.element(
            tag: 'figcaption',
            children: [Component.text('Pulse Ring, one of Amped\'s own presets: a ring that swells with the bass.')],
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

  /// A link to another site, which opens in a new tab.
  static Component _external(String href, String label, {String? classes}) => a(
    classes: classes,
    href: href,
    attributes: {'target': '_blank', 'rel': 'noopener'},
    [Component.text(label)],
  );

  /// The steps for getting past a system's warning about an unsigned app, in
  /// a dialog that stays closed until a download opens it.
  static Component _installHelp(
    String system, {
    required String title,
    required String why,
    required List<List<Component>> steps,
    String? after,
    Component? more,
  }) => Component.element(
    tag: 'dialog',
    id: 'help-$system',
    classes: 'install-help',
    attributes: {'aria-labelledby': 'help-$system-title'},
    children: [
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
        Component.element(
          tag: 'form',
          attributes: {'method': 'dialog'},
          children: [
            Component.element(
              tag: 'button',
              classes: 'button',
              children: [Component.text('Got it')],
            ),
          ],
        ),
      ]),
    ],
  );

  static Component _text(String words) => Component.text(words);

  /// The name of a button, menu or message, as the system shows it.
  static Component _name(String words) =>
      Component.element(tag: 'strong', children: [Component.text(words)]);

  /// The words of a heading whose colors shift.
  static Component _shine(String words) =>
      span(classes: 'shine', [Component.text(words)]);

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
              Component.element(
                tag: 'source',
                attributes: {
                  'srcset': 'images/modern.webp',
                  'type': 'image/webp',
                  'media': '(prefers-reduced-motion: no-preference)',
                },
              ),
              img(
                src: 'images/modern.png',
                alt: 'The Amped Modern skin, with its player and playlist '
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

  /// A picture of a skin, with the canvas player.js animates over it.
  static Component _player(
    String name,
    String description, {
    required int width,
    required int height,
    required int skinWidth,
  }) => div(
    classes: 'stage',
    attributes: {'data-tilt': ''},
    [
      div(classes: 'tilt', [
        div(classes: 'player', [
          img(
            src: 'images/$name.png',
            alt: description,
            width: width,
            height: height,
          ),
          Component.element(
            tag: 'canvas',
            attributes: {
              'width': '$width',
              'height': '$height',
              'data-player': name,
              'data-skin-width': '$skinWidth',
              'aria-hidden': 'true',
            },
          ),
        ]),
      ]),
    ],
  );
}

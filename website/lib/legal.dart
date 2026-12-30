// Each paragraph is one string written over several lines, so it is read as
// one: that is what the adjacent strings in the lists below are.
// ignore_for_file: no_adjacent_strings_in_list

import "package:amped_website/common/styles/colors.dart";
import "package:amped_website/common/styles/wrap.dart";
import "package:jaspr/dom.dart";
import "package:jaspr/jaspr.dart";

/// A heading and the paragraphs under it.
typedef _Section = (String, List<String>);

/// A page of legal text: the privacy policy or the terms and conditions.
class LegalPage extends StatelessComponent {
  const LegalPage._(this.title, this._updated, this._sections);

  static const privacy = LegalPage._("Privacy Policy", "December 30, 2026", _privacy);
  static const terms = LegalPage._("Terms and Conditions", "November 30, 2026", _terms);

  static const _privacy = <_Section>[
    (
      "The short version",
      [
        "Amped collects no data. There are no accounts with us, no analytics, "
            "no telemetry, no advertising and no tracking. We don't receive, "
            "sell or share anything about you, your music or how you use Amped.",
      ],
    ),
    (
      "What stays on your device",
      [
        "Your library, playlists, settings, ratings, logs and sign-in details "
            "are kept on your own computer, phone or tablet. Ratings are also "
            "saved to a media server you connect, if that server keeps them.",
        "On phones and tablets, Amped reads the music on your device only "
            "once you allow it or choose a folder or files. It stays on your "
            "device.",
      ],
    ),
    (
      "When Amped goes online",
      [
        "Amped checks this website for a new version when it starts and "
            "every hour while it runs, unless you turn that off in "
            "Preferences. Copies from Google Play, the App Store, the Mac App "
            "Store and the Microsoft Store don't check: the store updates "
            "them. The check sends nothing about you or your library. If you "
            "have Amped download a new version, or let it update "
            "automatically, it downloads it from GitHub.",
        "Otherwise, Amped connects to other services to do what you ask of it. "
            "These include the servers, shares, streams, podcasts and accounts "
            "you add (such as Plex, Jellyfin, Subsonic, Audiobookshelf and "
            "SoundCloud); Apple's iTunes search for podcasts and cover art, "
            "including when a skin shows a cover from the internet, which "
            "sends the artist and album names; AcoustID and MusicBrainz when "
            "you look up tags, which sends an audio fingerprint, the track "
            "length and the matching recording IDs; MusicBrainz again if you "
            'turn on "Use an online service to improve guest artist '
            'detection", which '
            "sends the artist names in your library, including those from "
            "servers you have added; and the Internet Archive "
            "(archive.org) and gnome-look.org, through its OpenDesktop service, "
            "when you browse or download skins. If none of the skin sites can "
            "be reached, Amped opens a connection to a public name server "
            "(1.1.1.1 or 9.9.9.9) to tell whether you are offline, and sends "
            "nothing over it.",
        "Any remote host Amped connects to, including URLs you enter, media "
            "servers and sources you add and the services above, may collect "
            "data, such as your IP address and what you request. We don't "
            "send them anything more than what's necessary, but we have no "
            "control over what they collect or what they do with it. Their own "
            "privacy policies and practices apply.",
      ],
    ),
    (
      "Bug reports",
      [
        "Nothing is reported automatically. If you choose to report a bug, "
            "Amped copies details about your system and its log to your "
            "clipboard and opens a GitHub issue form with them filled in. "
            "Nothing is posted until you submit it. Issues are public, so read "
            "them over first.",
      ],
    ),
    (
      "This website",
      [
        "This website sets no cookies, runs no analytics and loads no "
            "third-party trackers. It is hosted on Google App Engine, and "
            "Google, as the host, may keep standard server logs, such as IP "
            "addresses, of requests to it, including the app's update checks. "
            "We don't use those logs to identify or track anyone.",
        "Downloads, source code and bug reports are on GitHub, and links to "
            "other sites leave this one. Their own privacy policies apply.",
      ],
    ),
    (
      "The Visualizer Studio",
      [
        "The studio on this website runs in your browser. There are no "
            "accounts, and nothing you write or open there is uploaded unless "
            "you open or post a share link. Such a link holds the preset, and "
            "the website reads it to draw the link's preview. It stores "
            "nothing, though standard server logs may hold the address.",
        "The studio keeps your work, your settings for it and your sample song title "
            "in your browser's local storage, so that it is still there when "
            "you come back. Clearing this site's data in your browser removes "
            "it.",
        "Preset and audio files you open there are read by your browser and "
            "stay on your device. If you choose to use your microphone, your "
            "browser asks for your permission first. Its sound only moves the "
            "picture: it isn't played back, recorded, stored or sent "
            "anywhere.",
      ],
    ),
    (
      "Changes",
      [
        "If this policy changes, the new version will be posted on this page "
            "with a new date.",
      ],
    ),
  ];

  static const _terms = <_Section>[
    (
      "Agreement",
      [
        "By downloading or using Amped, or using this website, you agree to "
            "these terms. If you don't agree, don't use them.",
      ],
    ),
    (
      "No warranty",
      [
        'Amped and this website are provided "as is" and "as available", with '
            "all faults and without warranty of any kind, express, implied or "
            "statutory, including any implied warranty of merchantability, "
            "fitness for a particular purpose, title, accuracy or "
            "non-infringement. We don't promise that they will work, be free "
            "of errors or harmful components, stay available or keep your data "
            "safe.",
      ],
    ),
    (
      "No liability or responsibility",
      [
        "We assume no responsibility or liability, express, implied or "
            "otherwise. To the fullest extent permitted by law, the authors, "
            "contributors and distributors of Amped are not liable for any "
            "claim, loss or damage of any kind, whether direct, indirect, "
            "incidental, special, consequential or punitive, including lost or "
            "damaged data, files or tags, lost profits, or damage to your "
            "hardware or software, arising from Amped or this website, even if "
            "told that such damage was possible.",
        "You use Amped and this website entirely at your own risk. Keep "
            "backups of anything you care about.",
      ],
    ),
    (
      "Your content and conduct",
      [
        "You are responsible for what you play, download, stream, edit and "
            "share with Amped, and for having the right to do so. You are also "
            "responsible for following the law and the terms of any service "
            "you use through it.",
      ],
    ),
    (
      "Other people's services and content",
      [
        "Amped can connect to services, and this website links to sites, that "
            "we don't run. Skins are made by other people. We don't control "
            "or endorse any of these and take no responsibility for them. "
            "Their names and trademarks belong to their owners, and naming "
            "them doesn't mean they are affiliated with or endorse Amped.",
      ],
    ),
    (
      "Your legal rights",
      [
        "Some places don't allow certain warranties or liability to be "
            "excluded. Where that is so, these exclusions apply only as far as "
            "the law allows. If part of these terms can't be enforced, the "
            "rest still applies.",
      ],
    ),
    (
      "Changes",
      [
        "We may change these terms. The new version will be posted on this "
            "page with a new date, and using Amped or this website after that "
            "means you accept it.",
      ],
    ),
  ];

  final String title;

  /// When the page's text last changed.
  final String _updated;
  final List<_Section> _sections;

  @override
  Component build(BuildContext context) {
    return Component.fragment([
      Document.head(title: "Amped - $title"),
      article(
        styles: Wrap.styles.combine(
          Styles(
            maxWidth: 720.px,
            padding: Padding.only(top: 40.px, bottom: 72.px),
          ),
        ),
        [
          h1(
            styles: const Styles(
              margin: Margin.zero,
              fontSize: Unit.expression("clamp(2.2rem, 6vw, 3.2rem)"),
              lineHeight: Unit.expression("1.1"),
            ),
            [Component.text(title)],
          ),
          p(
            styles: Styles(color: AppColors.muted, fontSize: 0.9.rem),
            [Component.text("Last updated $_updated")],
          ),
          for (final (heading, paragraphs) in _sections) ...[
            _heading(heading),
            for (final words in paragraphs) _paragraph([Component.text(words)]),
          ],
          _heading("Questions"),
          _paragraph([
            const Component.text("Open an issue on "),
            const a(
              href: "https://github.com/hanskokx/amped/issues",
              attributes: {"target": "_blank", "rel": "noopener"},
              [Component.text("GitHub")],
            ),
            const Component.text("."),
          ]),
        ],
      ),
    ]);
  }

  Component _heading(String words) => h2(
    styles: Styles(
      margin: Margin.only(top: 40.px, bottom: Unit.zero),
      fontSize: 1.3.rem,
    ),
    [Component.text(words)],
  );

  Component _paragraph(List<Component> children) => p(styles: const Styles(color: AppColors.muted), children);
}

import "package:amped_website/common/download/download.dart";
import "package:amped_website/common/platform/badges/arch_badge.dart";
import "package:amped_website/common/platform/badges/os/source_code.dart";
import "package:amped_website/common/platform/badges/package_badge.dart";
import "package:amped_website/common/platform/os.dart";
import "package:amped_website/common/styles/reveal.dart";
import "package:amped_website/home/hero/downloads/install_help/install_help.dart";
import "package:jaspr/dom.dart";
import "package:jaspr/jaspr.dart";
import "package:universal_web/web.dart";

class DownloadsForOS extends StatelessComponent {
  final List<Download?> downloads;
  final bool useAltBadges;

  const DownloadsForOS({
    this.useAltBadges = false,
    this.downloads = const [],
    super.key,
  });

  @override
  Component build(BuildContext context) {
    return div(
      [
        for (final Download? d in downloads)
          if (d != null) ...[
            Reveal(
              tag: "li",
              delayMs: (120 * downloads.indexOf(d)) + 120,
              styles: Styles(
                display: Display.flex,
                minWidth: Unit.zero,
                alignItems: AlignItems.center,
                gap: Gap.all(8.px),
              ),
              [
                // Package type badge
                switch (useAltBadges) {
                  // Above "all downloads"
                  true => switch (d.os == Os.linux) {
                    // Linux
                    true => PackageBadge(d.format),
                    // All other OSes
                    false => const Component.empty(),
                  },
                  // Below "all downloads"
                  false => span(
                    styles: Styles(
                      display: Display.flex,
                      width: 24.px,
                      justifyContent: JustifyContent.center,
                      alignItems: AlignItems.center,
                    ),
                    [d.os?.badge ?? const SourceCode()],
                  ),
                },

                // Architecture badge
                ArchBadge(d.arch, d.os),

                DownloadLink(d.url.toString(), d.name, d.os?.name),
              ],
            ),
          ],
      ],
    );
  }
}

@client
class DownloadLink extends StatefulComponent {
  const DownloadLink(this.url, this.name, this.os, {super.key});

  final String url;
  final String name;
  final String? os;

  @override
  State<DownloadLink> createState() => _DownloadLinkState();
}

class _DownloadLinkState extends State<DownloadLink> {
  bool modalOpen = false;

  /// The help for this download's system, or `null` when it needs none.
  late final InstallHelp? help = InstallHelp.forOs(Os.values.asNameMap()[component.os]);

  void _close() => setState(() => modalOpen = false);

  @override
  Component build(BuildContext context) {
    return div(
      // Lets the row shrink below the width of its filename, so the filename
      // can be shortened rather than push the page wider than the screen.
      // `contain: inline-size` keeps the filename from counting towards the
      // width of the list, which the unseen copy of every row sets instead.
      styles: const Styles(minWidth: Unit.zero, raw: {"flex": "1 1 0", "contain": "inline-size"}),
      [
        a(
          href: component.url,
          classes: "download-link",
          target: Target.blank,
          onClick: () {
            if (help != null) setState(() => modalOpen = true);
            window.open(component.url.toString(), "_blank", "noopener,noreferrer");
          },
          [
            // The name is cut in the middle, where there's no room for all of
            // it, so that the end (the format) always shows.
            span(classes: "download-link-head", [Component.text(_head)]),
            span(classes: "download-link-tail", [Component.text(_tail)]),
          ],
        ),
        ?help?.modal(open: modalOpen, onClose: _close),
      ],
    );
  }

  /// How much of the end of a filename stays in view.
  static const int _tailLength = 12;

  String get _head => component.name.length > _tailLength
      ? component.name.substring(0, component.name.length - _tailLength)
      : component.name;

  String get _tail =>
      component.name.length > _tailLength ? component.name.substring(component.name.length - _tailLength) : "";
}

/// How a download's filename is cut to fit, with its end always in view.
@css
List<StyleRule> get downloadLinkStyles => [
  css(".download-link").styles(
    display: Display.inlineFlex,
    maxWidth: 100.percent,
    alignItems: AlignItems.baseline,
    raw: {"white-space": "nowrap"},
  ),
  css(".download-link-head").styles(
    minWidth: Unit.zero,
    overflow: Overflow.hidden,
    textOverflow: TextOverflow.ellipsis,
  ),
  css(".download-link-tail").styles(raw: {"flex": "none"}),
  // The arrow after the link stays whole.
  css(".download-link::after").styles(raw: {"flex": "none", "align-self": "center"}),
];

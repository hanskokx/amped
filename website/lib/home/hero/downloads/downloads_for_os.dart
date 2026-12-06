import 'package:amped_website/common/download/download.dart';
import 'package:amped_website/common/platform/badges/arch_badge.dart';
import 'package:amped_website/common/platform/badges/os/source_code.dart';
import 'package:amped_website/common/platform/badges/package_badge.dart';
import 'package:amped_website/common/platform/os.dart';
import 'package:amped_website/common/styles/reveal.dart';
import 'package:amped_website/home/hero/downloads/install_help/install_help.dart';
import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';
import 'package:universal_web/web.dart';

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
              delayMs: (120 * downloads.indexOf(d)) + 120,
              li(
                styles: Styles(
                  display: Display.flex,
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
                      false => Component.empty(),
                    },
                    // Below "all downloads"
                    false => span(
                      styles: Styles(
                        display: Display.flex,
                        width: 24.px,
                        justifyContent: JustifyContent.center,
                        alignItems: AlignItems.center,
                      ),
                      [d.os?.badge ?? SourceCode()],
                    ),
                  },

                  // Architecture badge
                  ArchBadge(d.arch, d.os),

                  DownloadLink(d.url.toString(), d.name, d.os?.name),
                ],
              ),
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
    return div([
      a(
        href: component.url,
        target: Target.blank,
        onClick: () {
          if (help != null) setState(() => modalOpen = true);
          window.open(component.url.toString(), '_blank', 'noopener,noreferrer');
        },
        [Component.text(component.name)],
      ),
      ?help?.modal(open: modalOpen, onClose: _close),
    ]);
  }
}

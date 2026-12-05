import 'package:amped_website/common/components/modal.dart';
import 'package:amped_website/common/download/download.dart';
import 'package:amped_website/common/platform/badges/arch_badge.dart';
import 'package:amped_website/common/platform/badges/os/source_code.dart';
import 'package:amped_website/common/platform/badges/package_badge.dart';
import 'package:amped_website/common/platform/os.dart';
import 'package:amped_website/common/styles/button.dart';
import 'package:amped_website/common/styles/colors.dart';
import 'package:amped_website/common/styles/reveal.dart';
import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';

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

  Component modalTitle = Component.empty();
  List<Component> modalBody = [];

  @override
  Component build(BuildContext context) {
    return div([
      a(
        href: component.url,
        target: Target.blank,
        onClick: () {
          switch (component.os) {
            case "android" || "chromeos":
              modalOpen = true;
              modalTitle = Component.text('Installing the Amped APK on Android');
              modalBody = [
                div(
                  styles: Styles(
                    color: AppColors.muted,
                  ),
                  [
                    p([
                      Component.text(
                        'Google Play is the simplest way to get Amped. If you install the APK file from GitHub instead, Android asks you to allow that first.',
                      ),
                    ]),
                    ol(
                      styles: Styles(
                        padding: Spacing.only(left: 1.4.em),
                        boxSizing: BoxSizing.borderBox,
                        color: AppColors.text,
                        textAlign: TextAlign.start,
                        lineHeight: 1.55.em,
                      ),
                      [
                        li([Component.text("Download the APK on your phone or tablet and open it.")]),
                        li([
                          Component.text("If Android says it can't install unknown apps, tap "),
                          span(styles: Styles(fontWeight: FontWeight.bold), [Component.text("Settings")]),
                          Component.text(" and allow your browser or file app to install them."),
                        ]),
                        li([
                          Component.text("Tap "),
                          span(styles: Styles(fontWeight: FontWeight.bold), [Component.text("Install")]),
                          Component.text(
                            ". If Google Play Protect asks about the app, you can choose to install it anyway. ",
                          ),
                        ]),
                        li([
                          Component.text("You may first need to "),
                          a(
                            href: "https://support.google.com/android/answer/17588095",
                            target: Target.blank,
                            [Component.text("allow app installs from unverified developers")],
                          ),
                          Component.text(" on your device."),
                        ]),
                      ],
                    ),
                    p([Component.text("To update, install the newer APK over the old one. Your settings stay.")]),
                    p([
                      Component.text(
                        "Only do this for a copy you downloaded from this site or from Amped's releases on GitHub.",
                      ),
                    ]),
                  ],
                ),
              ];
              setState(() {});
            default:
          }

          // window.open(component.url.toString(), '_blank', 'noopener,noreferrer');
        },
        [Component.text(component.name)],
      ),

      Modal(
        open: modalOpen,
        onClose: () {
          modalOpen = false;
          setState(() {});
        },
        title: modalTitle,
        children: [
          ...modalBody,
        ],
        actions: [
          Button.primary(
            events: events(
              onClick: () {
                modalOpen = false;
                setState(() {});
              },
            ),
            [Component.text('Got it')],
          ),
        ],
      ),
    ]);
  }
}

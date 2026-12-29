import "package:amped_website/common/components/external_link_badge.dart";
import "package:amped_website/common/components/platform_info_provider.dart";
import "package:amped_website/common/components/smooth_size.dart";
import "package:amped_website/common/download/download.dart";
import "package:amped_website/common/download/release.dart";
import "package:amped_website/common/links.dart";
import "package:amped_website/common/platform/arch.dart";
import "package:amped_website/common/platform/os.dart";
import "package:amped_website/common/platform/platform.dart";
import "package:amped_website/common/styles/button.dart";
import "package:amped_website/home/hero/downloads/all_downloads.dart";
import "package:amped_website/home/hero/downloads/alt_store.dart";
import "package:amped_website/home/hero/downloads/alternative_downloads.dart";
import "package:amped_website/home/hero/downloads/download_platform_selector.dart";
import "package:amped_website/home/hero/downloads/google_play.dart";
import "package:amped_website/home/hero/downloads/install_help/install_help.dart";
import "package:amped_website/home/hero/downloads/os_selector.dart";
import "package:amped_website/home/hero/downloads/release_notes.dart";
import "package:amped_website/home/hero/downloads/webos_museum.dart";
import "package:arcane_helper_utils/arcane_helper_utils.dart";
import "package:jaspr/dom.dart";
import "package:jaspr/jaspr.dart";
import "package:universal_web/web.dart";

@client
class DownloadPicker extends StatefulComponent {
  const DownloadPicker({this.releaseJson, super.key});

  final String? releaseJson;

  @override
  State<DownloadPicker> createState() => _DownloadPickerState();
}

class _DownloadPickerState extends State<DownloadPicker> {
  Release? release;

  /// The install help being shown, or `null` while it's closed.
  InstallHelp? help;

  @override
  void initState() {
    super.initState();
    if (component.releaseJson.isNotEmptyOrNull) release = Release.parse(component.releaseJson!);
  }

  @override
  Component build(BuildContext context) {
    final PlatformInfo info = PlatformScope.of(context);
    final Os os = DownloadPlatformScope.of(context);

    final Arch arch = info.arch;

    final Download? best = release?.best(os, arch);

    String archString = switch (arch) {
      Arch.ARM64 => "ARM",
      Arch.x86_64 || Arch.unknown => "",
    };

    if (os == Os.macos && arch == Arch.ARM64) {
      archString = "Apple Silicon";
    }

    return div(
      styles: const Styles(
        display: Display.inlineBlock,
        // Never wider than the screen, however wide the unseen copies of the
        // rows (which hold the list's width) would like it to be.
        maxWidth: Unit.expression("min(640px, 100%)"),
        margin: Spacing.symmetric(horizontal: Unit.auto),
        textAlign: TextAlign.center,
      ),
      [
        // The content changes size with the system chosen, so its height
        // glides rather than jumps.
        SmoothSize(height: true, [
          // Release notes
          // Not for webOS, which the latest release isn't built for.
          ReleaseNotes(os == Os.webos ? null : release),
          // OS Selectors
          OsSelector(release: release),
          // Primary download
          ...switch (best is Download && release != null) {
            true => [
              switch (best!.os) {
                Os.webos => const WebOsMuseum(),
                Os.ios => const AltStore(),
                Os.android || Os.chromeos => div(
                  styles: Styles(
                    margin: Margin.only(top: 24.px, bottom: 16.px),
                  ),
                  const [GooglePlay()],
                ),
                _ => Button.primary(
                  animateWidth: true,
                  events: events(
                    onClick: () {
                      if (!kIsWeb) return;
                      window.open(best.url.toString(), "_blank");
                      final InstallHelp? osHelp = InstallHelp.forOs(best.os);
                      if (osHelp != null) setState(() => help = osHelp);
                    },
                  ),

                  [
                    Component.text(
                      [
                        "Download for ${os.platform}",
                        os == Os.linux ? " .${best.format.label}" : "",
                        archString.isNotEmpty ? "($archString)" : "",
                      ].join(" "),
                    ),
                    const ExternalLinkBadge(),
                  ],
                ),
              },

              // Alternative downloads for the platform
              if ([...?release?.alternatives(os, arch)].isNotEmpty || [Os.android, Os.chromeos, Os.ios].contains(os))
                AlternativeDownloads(release, os: os, arch: arch),
            ],
            // Releases loading or failed to load
            false => [
              Button.primary(
                animateWidth: true,
                events: events(
                  onClick: () {
                    if (!kIsWeb) return;
                    window.open(Links.releases.toString(), "_blank");
                  },
                ),
                const [
                  Component.text("Download latest"),
                  ExternalLinkBadge(),
                ],
              ),
            ],
          },
        ]),

        // All Downloads opens and closes with an animation of its own, which
        // the height above would only fight with.
        AllDownloads(
          release: release,
        ),

        // Install help for the primary download
        ?help?.modal(open: true, onClose: () => setState(() => help = null)),
      ],
    );
  }
}

import 'package:amped_website/common/components/external_link_badge.dart';
import 'package:amped_website/common/components/platform_info_provider.dart';
import 'package:amped_website/common/download/download.dart';
import 'package:amped_website/common/download/release.dart';
import 'package:amped_website/common/links.dart';
import 'package:amped_website/common/platform/arch.dart';
import 'package:amped_website/common/platform/os.dart';
import 'package:amped_website/common/platform/platform.dart';
import 'package:amped_website/common/styles/button.dart';
import 'package:amped_website/home/hero/downloads/all_downloads.dart';
import 'package:amped_website/home/hero/downloads/alternative_downloads.dart';
import 'package:amped_website/home/hero/downloads/download_platform_selector.dart';
import 'package:amped_website/home/hero/downloads/google_play.dart';
import 'package:amped_website/home/hero/downloads/os_selector.dart';
import 'package:amped_website/home/hero/downloads/release_notes.dart';
import 'package:arcane_helper_utils/arcane_helper_utils.dart';
import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';
import 'package:universal_web/web.dart';

@client
class DownloadPicker extends StatefulComponent {
  const DownloadPicker({this.releaseJson, super.key});

  final String? releaseJson;

  @override
  State<DownloadPicker> createState() => _DownloadPickerState();
}

class _DownloadPickerState extends State<DownloadPicker> {
  Release? release;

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
      styles: Styles(
        display: Display.inlineBlock,
        maxWidth: 480.px,
        margin: Spacing.symmetric(horizontal: Unit.auto),
        textAlign: TextAlign.center,
      ),
      [
        // Release notes
        ReleaseNotes(release),
        // OS Selectors
        OsSelector(release: release),
        // Primary download
        ...switch (best is Download && release != null) {
          true => [
            switch (best!.os) {
              Os.android || Os.chromeos => div(
                styles: Styles(
                  margin: Margin.only(top: 24.px, bottom: 16.px),
                ),
                [GooglePlay()],
              ),
              _ => Button.primary(
                events: events(
                  onClick: () {
                    if (!kIsWeb) return;
                    window.open(best.url.toString(), '_blank');
                    switch (best.os) {
                      case Os.windows:
                        print("Provide Windows instructions");
                        break;
                      case Os.macos:
                        print("Provide macOS instructions");
                        break;
                      case Os.ios:
                        print("Provide iOS instructions");
                        break;
                      case Os.chromeos:
                        print("Provide ChromeOS instructions");
                        break;
                      case Os.linux:
                      case Os.android:
                      case Os.unknown:
                      case null:
                        break;
                    }
                  },
                ),

                [
                  Component.text(
                    [
                      'Download for ${os.platform}',
                      os == Os.linux ? " .${best.format.label}" : "",
                      archString.isNotEmpty ? "($archString)" : "",
                    ].join(" "),
                  ),
                  ExternalLinkBadge(),
                ],
              ),
            },

            // Alternative downloads for the platform
            if ([...?release?.alternatives(os, arch)].isNotEmpty || [Os.android, Os.chromeos].contains(os))
              AlternativeDownloads(release, os: os, arch: arch),
          ],
          // Releases loading or failed to load
          false => [
            Button.primary(
              events: events(
                onClick: () {
                  if (!kIsWeb) return;
                  window.open(Links.releases.toString(), '_blank');
                },
              ),
              [
                Component.text('Download latest'),
                ExternalLinkBadge(),
              ],
            ),
          ],
        },

        // All Downloads
        AllDownloads(
          release: release,
        ),
      ],
    );
  }
}

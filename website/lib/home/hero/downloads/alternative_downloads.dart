import "package:amped_website/common/download/download.dart";
import "package:amped_website/common/download/release.dart";
import "package:amped_website/common/platform/arch.dart";
import "package:amped_website/common/platform/os.dart";
import "package:amped_website/common/styles/colors.dart";
import "package:amped_website/home/hero/downloads/downloads_for_os.dart";
import "package:amped_website/home/hero/downloads/downloads_sizer.dart";
import "package:jaspr/dom.dart";
import "package:jaspr/jaspr.dart";

class AlternativeDownloads extends StatelessComponent {
  final Release? release;
  final Os os;
  final Arch arch;

  const AlternativeDownloads(this.release, {required this.os, required this.arch, super.key});

  @override
  Component build(BuildContext context) {
    final List<Download> downloads = [...?release?.alternatives(os, arch)];

    if ([Os.android, Os.chromeos].contains(os)) {
      downloads
        ..clear()
        ..addAll([...?release?.downloads]..removeWhere((d) => d.os != Os.android));
    }

    // The IPA is the best download there is, but AltStore's badge is in its place.
    if (os == Os.ios) {
      downloads
        ..clear()
        ..addAll([...?release?.forOs(Os.ios)]);
    }

    if (downloads.isEmpty) return const Component.empty();

    return div([
      const small(styles: Styles(color: AppColors.muted), [Component.text("Alternative downloads")]),
      // As wide as its widest row, and centered, so the rows stay lined up
      // with each other.
      div(
        styles: Styles(
          width: Unit.fitContent,
          maxWidth: 100.percent,
          margin: const Margin.symmetric(horizontal: Unit.auto),
          textAlign: TextAlign.left,
        ),
        [
          DownloadsForOS(
            downloads: downloads,
            useAltBadges: true,
          ),
          // The width of the longest, whichever system is chosen, so the list
          // doesn't shift sideways when it changes.
          DownloadsSizer(
            [...?release?.downloads].where((d) => d.os != null).toList(),
            useAltBadges: true,
          ),
        ],
      ),
    ]);
  }
}

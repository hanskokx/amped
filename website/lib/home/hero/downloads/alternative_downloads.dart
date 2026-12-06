import 'package:amped_website/common/download/download.dart';
import 'package:amped_website/common/download/release.dart';
import 'package:amped_website/common/platform/arch.dart';
import 'package:amped_website/common/platform/os.dart';
import 'package:amped_website/common/styles/colors.dart';
import 'package:amped_website/home/hero/downloads/downloads_for_os.dart';
import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';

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

    if (downloads.isEmpty) return Component.empty();

    return ul(
      styles: Styles(
        padding: Spacing.zero,
        listStyle: ListStyle.none,
      ),
      [
        small(styles: Styles(color: AppColors.muted), [Component.text("Alternative downloads")]),
        DownloadsForOS(
          downloads: downloads,
          useAltBadges: true,
        ),
      ],
    );
  }
}

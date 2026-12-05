import 'package:amped_website/common/download/release.dart';
import 'package:amped_website/common/platform/os.dart';
import 'package:amped_website/common/styles/button.dart';
import 'package:amped_website/home/hero/downloads/download_platform_selector.dart';
import 'package:amped_website/home/hero/downloads/downloads_for_os.dart';
import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';

class AllDownloads extends StatefulComponent {
  const AllDownloads({required this.release, super.key});

  final Release? release;

  @override
  State<AllDownloads> createState() => _AllDownloadsState();
}

class _AllDownloadsState extends State<AllDownloads> {
  bool open = false;

  @override
  void initState() {
    super.initState();
  }

  @override
  Component build(BuildContext context) {
    if (component.release == null) {
      return Component.empty();
    }

    final List<Os> oses = [...?component.release?.availableOs]
      ..removeWhere((o) => o == DownloadPlatformScope.maybeOf(context))
      ..sort((Os a, Os b) {
        if (a.isMobileOs != b.isMobileOs) {
          return a.isMobileOs ? -1 : 1;
        }
        return a.platform.compareTo(b.platform);
      });

    final List<Os> mobileOses = oses.where((o) => o.isMobileOs).toList();
    final List<Os> otherOses = oses.where((o) => !o.isMobileOs).toList()
      ..sort((Os a, Os b) {
        // Sort Linux last
        if (a == Os.linux) return 1;

        return a.name.compareTo(b.name);
      });

    return div(
      [
        Button.toggle(
          expanded: open,
          events: events(
            onClick: () => setState(() => open = !open),
          ),
          [Component.text("All Downloads")],
        ),
        if (open)
          ul(
            styles: Styles(
              padding: Padding.zero,
              listStyle: ListStyle.none,
            ),
            [
              // Mobile OSes
              for (final Os o in mobileOses) ...[
                DownloadsForOS(downloads: [...?component.release?.forOs(o)]),
              ],

              // Desktop OSes
              for (final Os o in otherOses) ...[
                div(
                  styles: Styles(
                    margin: Margin.only(top: 16.px),
                  ),
                  [
                    DownloadsForOS(downloads: [...?component.release?.forOs(o)]),
                  ],
                ),
              ],

              // Source Code
              div(
                styles: Styles(
                  margin: Margin.only(top: 16.px),
                ),
                [
                  DownloadsForOS(downloads: [component.release?.source]),
                ],
              ),
            ],
          ),
      ],
    );
  }
}

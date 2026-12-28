import "package:amped_website/common/download/release.dart";
import "package:amped_website/common/platform/os.dart";
import "package:amped_website/common/styles/button.dart";
import "package:amped_website/home/hero/downloads/download_platform_selector.dart";
import "package:amped_website/home/hero/downloads/downloads_for_os.dart";
import "package:amped_website/home/hero/downloads/downloads_sizer.dart";
import "package:jaspr/dom.dart";
import "package:jaspr/jaspr.dart";

class AllDownloads extends StatefulComponent {
  const AllDownloads({required this.release, super.key});

  final Release? release;

  @override
  State<AllDownloads> createState() => _AllDownloadsState();
}

class _AllDownloadsState extends State<AllDownloads> {
  bool open = false;

  /// How long the list takes to open and to close.
  static const Duration _duration = Duration(milliseconds: 400);

  @override
  void initState() {
    super.initState();
  }

  @override
  Component build(BuildContext context) {
    if (component.release == null) {
      return const Component.empty();
    }

    final List<Os> oses = [...?component.release?.availableOs]
      ..removeWhere((o) => o == DownloadPlatformScope.maybeOf(context))
      ..sort((Os a, Os b) {
        if (a.isMobileOs != b.isMobileOs) {
          return a.isMobileOs ? -1 : 1;
        }
        return a.platform.compareTo(b.platform);
      });

    final List<Os> mobileOses = oses.where((o) => o.isMobileOs && o != Os.webos).toList();
    final List<Os> otherOses = oses.where((o) => !o.isMobileOs).toList()
      ..sort((Os a, Os b) {
        // Sort Linux last
        if (a == Os.linux) return 1;

        return a.name.compareTo(b.name);
      });

    return div(
      // Keeps clear of the download button above, which may have no
      // alternatives listed under it.
      styles: Styles(margin: Margin.only(top: 16.px)),
      [
        Button.toggle(
          expanded: open,
          events: events(
            onClick: () => setState(() => open = !open),
          ),
          const [Component.text("All Downloads")],
        ),
        // Always there, so that it can fold away: closed, it has no height
        // and can't be reached.
        div(
          styles: Styles(
            display: Display.grid,
            transition: const Transition("grid-template-rows", duration: _duration, curve: Curve.easeInOut),
            gridTemplate: GridTemplate(rows: GridTracks([GridTrack(TrackSize.fr(open ? 1 : 0))])),
          ),
          [
            div(
              attributes: {if (!open) "inert": ""},
              styles: Styles(
                minHeight: Unit.zero,
                opacity: open ? 1 : 0,
                visibility: open ? Visibility.visible : Visibility.hidden,
                overflow: Overflow.hidden,
                transition: const Transition.combine([
                  Transition("opacity", duration: _duration, curve: Curve.easeInOut),
                  Transition("transform", duration: _duration, curve: Curve.easeInOut),
                  // Hidden only once it has faded and folded.
                  Transition("visibility", duration: _duration),
                ]),
                transform: Transform.translate(y: open ? Unit.zero : (-12).px),
              ),
              [
                ul(
                  styles: Styles(
                    // As wide as its widest row, and centered, so the rows stay
                    // lined up with each other.
                    width: Unit.fitContent,
                    maxWidth: 100.percent,
                    padding: Padding.zero,
                    margin: const Margin.symmetric(horizontal: Unit.auto),
                    listStyle: ListStyle.none,
                    textAlign: TextAlign.left,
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

                    // LuneOS / Lunacy is last, after the systems still updated.
                    if (oses.contains(Os.webos))
                      div(
                        styles: Styles(
                          margin: Margin.only(top: 16.px),
                        ),
                        [
                          DownloadsForOS(downloads: [...?component.release?.forOs(Os.webos)]),
                        ],
                      ),

                    // Holds the list's width at that of its widest row, even though the
                    // system chosen is left out of it.
                    DownloadsSizer([...?component.release?.downloads, component.release?.source]),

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
            ),
          ],
        ),
      ],
    );
  }
}

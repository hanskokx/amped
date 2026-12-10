import "package:amped_website/common/download/download.dart";
import "package:amped_website/common/platform/badges/arch_badge.dart";
import "package:amped_website/common/platform/badges/package_badge.dart";
import "package:amped_website/common/platform/os.dart";
import "package:jaspr/dom.dart";
import "package:jaspr/jaspr.dart";

/// An unseen copy of every row in [downloads], which holds the width of the
/// block it sits in at that of the widest row.
///
/// The list on show changes with the system chosen, and so does how wide its
/// longest filename is. Without this, the list (centered, as wide as its
/// widest row) would step sideways each time. It has no height, can't be
/// reached, and is hidden from screen readers.
class DownloadsSizer extends StatelessComponent {
  const DownloadsSizer(this.downloads, {this.useAltBadges = false, super.key});

  final List<Download?> downloads;

  /// Whether the rows are laid out as the alternative downloads' are, which
  /// have no mark for the system.
  final bool useAltBadges;

  @override
  Component build(BuildContext context) {
    return div(
      attributes: const {"aria-hidden": "true"},
      styles: const Styles(
        height: Unit.zero,
        visibility: Visibility.hidden,
        overflow: Overflow.hidden,
        pointerEvents: PointerEvents.none,
      ),
      [
        for (final Download? d in downloads)
          if (d != null)
            div(
              styles: Styles(
                display: Display.flex,
                alignItems: AlignItems.center,
                gap: Gap.all(8.px),
              ),
              [
                if (!useAltBadges)
                  span(styles: Styles(width: 24.px), const [])
                else if (d.os == Os.linux)
                  PackageBadge(d.format),
                ArchBadge(d.arch, d.os),
                // A link, so that it gets the arrow every link out to another
                // site does.
                a(
                  href: d.url.toString(),
                  target: Target.blank,
                  attributes: const {"tabindex": "-1"},
                  [
                    Component.text(d.name),
                  ],
                ),
              ],
            ),
      ],
    );
  }
}

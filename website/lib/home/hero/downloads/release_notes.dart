import "package:amped_website/common/download/release.dart";
import "package:jaspr/dom.dart";
import "package:jaspr/jaspr.dart";

class ReleaseNotes extends StatelessComponent {
  final Release? release;

  const ReleaseNotes(this.release);

  @override
  Component build(BuildContext context) {
    if (release == null) return const Component.empty();

    return div(
      styles: Styles(
        margin: Spacing.only(left: 8.px, bottom: 8.px),
        textAlign: TextAlign.center,
        fontSize: 0.9.em,
      ),
      [
        a(
          href: release!.notes.toString(),
          target: Target.blank,
          [
            Component.text(
              [
                "Amped",
                release!.version,
                "release notes",
              ].join(" "),
            ),
          ],
        ),
      ],
    );
  }
}

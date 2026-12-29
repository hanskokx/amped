import "package:amped_website/common/links.dart";
import "package:amped_website/common/styles/colors.dart";
import "package:jaspr/dom.dart";
import "package:jaspr/jaspr.dart";

/// AltStore's badge, which opens Amped's page in AltStore, and what has to be
/// set up before it can.
class AltStore extends StatelessComponent {
  const AltStore({super.key});

  @override
  Component build(BuildContext context) {
    return div(
      styles: Styles(
        margin: Margin.only(top: 24.px, bottom: 16.px),
      ),
      [
        a(
          href: Links.altStoreAmped,
          // A picture link, so without the arrow other links out get.
          classes: "picture-link",
          target: Target.blank,
          [
            img(
              styles: Styles(
                display: Display.inlineBlock,
                width: Unit.auto,
                height: 48.px,
              ),
              src: "/images/altstore-badge.png",
              alt: "Download on AltStore",
            ),
          ],
        ),
        p(
          styles: Styles(
            maxWidth: 30.em,
            margin: Margin.only(top: 12.px, bottom: Unit.zero, left: Unit.auto, right: Unit.auto),
            color: AppColors.muted,
            fontSize: 0.9.rem,
          ),
          const [
            Component.text("You need "),
            a(href: Links.altStore, target: Target.blank, [Component.text("AltStore Classic")]),
            Component.text(" on your iPhone or iPad first, which takes a computer to set up."),
          ],
        ),
      ],
    );
  }
}

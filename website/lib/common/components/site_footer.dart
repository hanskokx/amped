import "package:amped_website/common/links.dart";
import "package:amped_website/common/styles/colors.dart";
import "package:jaspr/dom.dart";
import "package:jaspr/jaspr.dart";

/// The bottom of every page: copyright, trademarks and the links people look
/// for last.
class SiteFooter extends StatelessComponent {
  const SiteFooter({this.trademarks = false, super.key});

  /// Whether to say whose trademarks the page shows. The landing page does,
  /// for the Google Play badge.
  final bool trademarks;

  @override
  Component build(BuildContext context) {
    return footer(
      styles: Styles(
        padding: Padding.only(top: 32.px, bottom: 48.px),
        border: Border.only(
          top: BorderSide.solid(color: AppColors.line, width: 1.px),
        ),
        color: AppColors.muted,
        textAlign: TextAlign.center,
      ),
      [
        Component.text("©${DateTime.now().year} Amped."),
        if (trademarks)
          const small([
            p([Component.text("Google Play and the Google Play logo are trademarks of Google LLC.")]),
          ]),
        ul(
          styles: Styles(
            display: Display.flex,
            padding: Padding.zero,
            margin: Margin.symmetric(vertical: 16.px),
            flexWrap: FlexWrap.wrap,
            justifyContent: JustifyContent.center,
            gap: Gap(row: 8.px, column: 20.px),
            listStyle: ListStyle.none,
          ),
          const [
            li([
              a(href: Links.repository, target: Target.blank, [Component.text("Source")]),
            ]),
            li([
              a(href: "${Links.repository}/issues", target: Target.blank, [Component.text("Report a bug")]),
            ]),
            li([
              a(href: "/privacy", [Component.text("Privacy")]),
            ]),
            li([
              a(href: "/terms", [Component.text("Terms")]),
            ]),
          ],
        ),
      ],
    );
  }
}

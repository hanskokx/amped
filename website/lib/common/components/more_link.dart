import "package:jaspr/dom.dart";
import "package:jaspr/jaspr.dart";

/// A link to read more: on another site, or on a page of this one.
class MoreLink extends StatelessComponent {
  const MoreLink(this.label, {required this.href, this.layout, this.newTab = true, super.key});

  final String label;
  final String href;

  /// Whether it opens beside the site, as a link to another one does.
  final bool newTab;

  /// Where the link sits, on top of how it looks.
  final Styles? layout;

  @override
  Component build(BuildContext context) {
    return a(
      href: href,
      target: newTab ? Target.blank : null,
      classes: "more-link",
      styles: Styles.combine([
        const Styles(
          display: Display.inlineBlock,
          fontWeight: FontWeight.w700,
          textDecoration: TextDecoration.none,
        ),
        ?layout,
      ]),
      [Component.text(label)],
    );
  }

  @css
  static List<StyleRule> get styleRules => [
    css(".more-link:hover").styles(textDecoration: const TextDecoration(line: TextDecorationLine.underline)),
  ];
}

import "package:jaspr/dom.dart";
import "package:jaspr/jaspr.dart";

/// A link out to another site.
class MoreLink extends StatelessComponent {
  const MoreLink(this.label, {required this.href, this.layout, super.key});

  final String label;
  final String href;

  /// Where the link sits, on top of how it looks.
  final Styles? layout;

  @override
  Component build(BuildContext context) {
    return a(
      href: href,
      target: Target.blank,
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

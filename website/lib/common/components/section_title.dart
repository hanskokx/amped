import "package:jaspr/dom.dart";
import "package:jaspr/jaspr.dart";

/// The big heading that opens a section of the landing page.
class SectionTitle extends StatelessComponent {
  const SectionTitle(this.children, {super.key});

  final List<Component> children;

  /// What makes a heading a section's title. Anything that reveals a heading
  /// can wear it too.
  static final Styles styles = Styles(
    margin: Margin.only(top: Unit.zero, bottom: 8.px, left: Unit.zero, right: Unit.zero),
    fontSize: const Unit.expression("clamp(1.9rem, 4vw, 2.8rem)"),
    letterSpacing: (-0.02).em,
    lineHeight: 1.1.em,
  );

  @override
  Component build(BuildContext context) => h2(styles: styles, children);
}

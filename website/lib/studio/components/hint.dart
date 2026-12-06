import 'package:amped_website/common/styles/colors.dart';
import 'package:amped_website/studio/classes.dart';
import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';

/// A line of small print. The script writes some of its own, and lights up
/// the one under the editor, so these are styled by a class.
class Hint extends StatelessComponent {
  const Hint(this.text, {this.id, this.attributes, this.styles, super.key});

  final String text;
  final String? id;
  final Map<String, String>? attributes;
  final Styles? styles;

  @override
  Component build(BuildContext context) {
    return p(
      id: id,
      classes: StudioClasses.hint,
      styles: styles,
      attributes: attributes,
      [Component.text(text)],
    );
  }

  @css
  static List<StyleRule> get styleRules => [
    css('.${StudioClasses.hint}').styles(
      margin: Margin.zero,
      color: AppColors.muted,
      fontSize: 0.85.rem,
    ),
    css('.${StudioClasses.hint}.${StudioClasses.active}').styles(color: AppColors.hot),
    // Two in a row, as in a panel.
    css('.${StudioClasses.hint} + .${StudioClasses.hint}').styles(margin: Margin.only(top: 6.px)),
  ];
}

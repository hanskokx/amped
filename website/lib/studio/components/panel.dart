import 'package:amped_website/common/styles/colors.dart';
import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';

/// A box on the side of the preview, with a heading.
class Panel extends StatelessComponent {
  const Panel(this.title, this.children, {this.action, super.key});

  final String title;
  final List<Component> children;

  /// A small control across from the title, such as a reset button.
  final Component? action;

  @override
  Component build(BuildContext context) {
    return section(
      styles: Styles(
        padding: Padding.all(16.px),
        border: Border.all(color: AppColors.line, width: 1.px),
        radius: BorderRadius.circular(14.px),
        backgroundColor: AppColors.card,
      ),
      [
        div(
          styles: Styles(
            display: Display.flex,
            margin: Margin.only(bottom: 10.px),
            justifyContent: JustifyContent.spaceBetween,
            alignItems: AlignItems.center,
            gap: Gap.all(12.px),
          ),
          [
            h2(
              styles: Styles(
                margin: Margin.zero,
                fontSize: 1.05.rem,
              ),
              [Component.text(title)],
            ),
            ?action,
          ],
        ),
        ...children,
      ],
    );
  }
}

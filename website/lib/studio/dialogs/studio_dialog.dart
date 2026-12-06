import 'package:amped_website/common/styles/colors.dart';
import 'package:amped_website/studio/styles/studio_colors.dart';
import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';

/// A question the studio asks in a box over the page. The script opens it
/// with `showModal`; a button inside it closes it with its `value`, which the
/// script reads as the answer.
class StudioDialog extends StatelessComponent {
  const StudioDialog({required this.id, required this.title, required this.children, super.key});

  final String id;
  final String title;

  /// What the box says, then its buttons.
  final List<Component> children;

  @override
  Component build(BuildContext context) {
    return dialog(
      id: id,
      styles: Styles(
        width: Unit.expression('min(520px, 100% - 32px)'),
        padding: Padding.all(24.px),
        border: Border.all(color: StudioColors.overlayLine, width: 1.px),
        radius: BorderRadius.circular(16.px),
        shadow: BoxShadow(
          color: Color.rgba(0, 0, 0, 0.7),
          offsetX: Unit.zero,
          offsetY: 30.px,
          blur: 80.px,
        ),
        color: AppColors.text,
        backgroundColor: StudioColors.dialog,
      ),
      attributes: {'aria-labelledby': '$id-heading'},
      [
        form(
          method: FormMethod.dialog,
          [
            h2(
              id: '$id-heading',
              styles: Styles(margin: Margin.zero),
              [Component.text(title)],
            ),
            ...children,
          ],
        ),
      ],
    );
  }

  @css
  static List<StyleRule> get styleRules => [
    // A pseudo-element can't be styled from the element's own `styles`.
    css('dialog::backdrop').styles(backgroundColor: StudioColors.backdrop),
  ];
}

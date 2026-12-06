import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';

/// Buttons and the like side by side, wrapping where the room runs out.
class ButtonRow extends StatelessComponent {
  const ButtonRow(this.children, {this.id, this.styles, super.key});

  final String? id;

  final List<Component> children;

  /// What this row has besides the row, such as its margins.
  final Styles? styles;

  @override
  Component build(BuildContext context) {
    return div(
      id: id,
      styles: Styles(
        display: Display.flex,
        flexWrap: FlexWrap.wrap,
        alignItems: AlignItems.center,
        gap: Gap.all(8.px),
      ).combine(styles ?? Styles()),
      children,
    );
  }
}

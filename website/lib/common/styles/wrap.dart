import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';

class Wrap extends StatelessComponent {
  final List<Component> children;

  Wrap(this.children, {super.key});

  /// The column the site's content sits in, for anything that is the column
  /// itself instead of sitting in a [Wrap].
  static final Styles styles = Styles(
    width: Unit.expression('min(1100px, 100% - 48px)'),
    margin: Margin.symmetric(horizontal: Unit.expression('auto')),
  );

  @override
  Component build(BuildContext context) {
    return div(styles: styles, children);
  }
}

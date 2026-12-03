import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';

class Wrap extends StatelessComponent {
  final Component child;

  Wrap(this.child, {super.key});

  @override
  Component build(BuildContext context) {
    return div(
      styles: Styles(
        width: Unit.expression('min(1100px, 100% - 48px)'),
        margin: Margin.symmetric(horizontal: Unit.expression('auto')),
      ),
      [child],
    );
  }
}

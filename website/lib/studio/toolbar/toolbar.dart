import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';

/// The studio's title, the name of the document, and the line for what the
/// studio has to say about it.
class Toolbar extends StatelessComponent {
  const Toolbar({super.key});

  @override
  Component build(BuildContext context) {
    return div(
      styles: Styles(
        display: Display.flex,
        flexWrap: FlexWrap.wrap,
        justifyContent: JustifyContent.spaceBetween,
        alignItems: AlignItems.end,
        gap: Gap(row: 10.px, column: 20.px),
      ),
      [
        div(id: 'studio-title', [
          h1(
            styles: Styles(
              margin: Margin.zero,
              fontSize: 1.6.rem,
              letterSpacing: (-0.02).em,
              lineHeight: Unit.expression('1.2'),
            ),
            [Component.text('Visualizer Studio')],
          ),
        ]),
      ],
    );
  }
}

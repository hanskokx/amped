import "package:jaspr/dom.dart";
import "package:jaspr/jaspr.dart";

class ExternalLinkBadge extends StatelessComponent {
  const ExternalLinkBadge({this.color, super.key});

  final Color? color;

  @override
  Component build(BuildContext context) {
    return svg(
      styles: Styles(
        display: Display.inlineBlock,
        width: 0.75.em,
        height: 0.75.em,
        margin: Spacing.only(left: 0.35.em),
        color: color,
      ),
      attributes: const {
        "xmlns": "http://www.w3.org/2000/svg",
        "viewBox": "0 0 24 24",
        "fill": "none",
        "stroke": "currentColor",
        "stroke-width": "2.6",
        "stroke-linecap": "round",
        "stroke-linejoin": "round",
      },
      const [
        path(
          attributes: {"d": "M18 14v6H4V6h6M14 3h7v7M21 3l-10 10"},
          [],
        ),
      ],
    );
  }
}

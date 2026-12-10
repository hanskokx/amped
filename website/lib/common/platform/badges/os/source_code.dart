import "package:jaspr/dom.dart";
import "package:jaspr/jaspr.dart";

class SourceCode extends StatelessComponent {
  const SourceCode({super.key});

  @override
  Component build(BuildContext context) {
    return svg(
      viewBox: "0 0 24 24",
      styles: Styles(
        display: Display.inlineBlock,
        width: 18.px,
        height: 18.px,
      ),
      attributes: const {
        "fill": "currentColor",
        "role": "img",
        "aria-label": "Source code",
      },
      const [
        Component.element(
          tag: "title",
          children: [
            Component.text("Source code"),
          ],
        ),
        path(
          d: "M8.5 7 3 12l5.5 5M15.5 7 21 12l-5.5 5M13.5 4.5l-3 15",
          attributes: {
            "fill": "none",
            "stroke": "currentColor",
            "stroke-width": "2",
            "stroke-linecap": "round",
            "stroke-linejoin": "round",
          },
          [],
        ),
      ],
    );
  }
}

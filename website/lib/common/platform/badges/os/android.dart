import "package:jaspr/dom.dart";
import "package:jaspr/jaspr.dart";

class Android extends StatelessComponent {
  const Android({super.key});

  @override
  Component build(BuildContext context) {
    return svg(
      viewBox: "2 5 20 15",
      styles: Styles(
        display: Display.inlineBlock,
        width: 22.px,
        height: 18.px,
        color: const Color.rgba(120, 217, 139, 1),
      ),
      attributes: const {
        "fill": "currentColor",
        "role": "img",
        "aria-label": "Android",
      },
      const [
        Component.element(
          tag: "title",
          children: [
            Component.text("Android"),
          ],
        ),
        path(
          d: "M3 18a9 9 0 0 1 18 0z",
          [],
        ),
        path(
          d: "M7 11 5 7.5M17 11l2-3.5",
          attributes: {
            "stroke": "currentColor",
            "stroke-width": "1.6",
            "stroke-linecap": "round",
          },
          [],
        ),
        circle(
          cx: "8.3",
          cy: "14.5",
          r: "1.1",
          attributes: {"fill": "#000"},
          [],
        ),
        circle(
          cx: "15.7",
          cy: "14.5",
          r: "1.1",
          attributes: {"fill": "#000"},
          [],
        ),
      ],
    );
  }
}

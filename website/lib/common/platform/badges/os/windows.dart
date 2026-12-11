import "package:jaspr/dom.dart";
import "package:jaspr/jaspr.dart";

class Windows extends StatelessComponent {
  const Windows({super.key});

  @override
  Component build(BuildContext context) {
    return svg(
      viewBox: "0 0 24 24",
      styles: Styles(
        display: Display.inlineBlock,
        width: 18.px,
        height: 18.px,
        color: const Color.rgba(111, 188, 255, 1),
      ),
      attributes: const {
        "fill": "currentColor",
        "role": "img",
        "aria-label": "Windows",
      },
      const [
        Component.element(
          tag: "title",
          children: [
            Component.text("Windows"),
          ],
        ),
        path(
          d: "M3 3h8.5v8.5H3zM12.5 3H21v8.5h-8.5zM3 12.5h8.5V21H3zM12.5 12.5H21V21h-8.5z",
          [],
        ),
      ],
    );
  }
}

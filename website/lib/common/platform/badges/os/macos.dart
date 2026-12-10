import "package:jaspr/dom.dart";
import "package:jaspr/jaspr.dart";

class MacOS extends StatelessComponent {
  const MacOS({super.key});

  @override
  Component build(BuildContext context) {
    return svg(
      viewBox: "0 0 24 24",
      styles: Styles(
        display: Display.inlineBlock,
        width: 18.px,
        height: 18.px,
        color: const Color.rgba(217, 212, 232, 1),
      ),
      attributes: const {
        "fill": "currentColor",
        "role": "img",
        "aria-label": "macOS",
      },
      const [
        Component.element(
          tag: "title",
          children: [
            Component.text("macOS"),
          ],
        ),
        path(
          d: "M12 7.2c1-.1 2.2-1 3.8-.9 1.6.1 2.9.8 3.7 2-3.2 2-2.7 6.4.6 7.7-.7 1.9-2.6 5.2-4.6 5.2-1.3 0-1.9-.8-3.5-.8s-2.3.8-3.5.8C6.100 21.200 3.200 16.600 3.200 13c0-4 2.600-6.700 5.200-6.700 1.600 0 2.7.9 3.6.9z",
          [],
        ),
        path(
          d: "M11.8 5.9c-.1-2.5 2-4.7 4.3-4.9.3 2.6-2.1 4.9-4.3 4.9z",
          [],
        ),
      ],
    );
  }
}

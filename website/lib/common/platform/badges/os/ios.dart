import "package:amped_website/common/styles/colors.dart";
import "package:jaspr/dom.dart";
import "package:jaspr/jaspr.dart";

class IOS extends StatelessComponent {
  const IOS({super.key});

  @override
  Component build(BuildContext context) {
    return svg(
      viewBox: "0 0 30 18",
      styles: Styles(
        display: Display.inlineBlock,
        width: 30.px,
        height: 18.px,
        color: AppColors.text,
      ),
      attributes: const {
        "fill": "currentColor",
        "role": "img",
        "aria-label": "iOS",
      },
      const [
        Component.element(
          tag: "title",
          children: [
            Component.text("iOS"),
          ],
        ),
        rect(
          x: "0.5",
          y: "0.5",
          width: "29",
          height: "17",
          rx: "4.5",
          [],
        ),
        Component.element(
          tag: "text",
          attributes: {
            "x": "15",
            "y": "13",
            "text-anchor": "middle",
            "font-family": "system-ui, sans-serif",
            "font-size": "11.5",
            "font-weight": "800",
            "fill": "#0e0b16",
          },
          children: [
            Component.text("iOS"),
          ],
        ),
      ],
    );
  }
}

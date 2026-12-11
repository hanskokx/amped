import "package:amped_website/common/styles/colors.dart";
import "package:jaspr/dom.dart";
import "package:jaspr/jaspr.dart";

class Linux extends StatelessComponent {
  const Linux({super.key});

  @override
  Component build(BuildContext context) {
    return svg(
      viewBox: "0 0 24 24",
      styles: Styles(
        display: Display.inlineBlock,
        width: 18.px,
        height: 18.px,
        color: AppColors.text,
      ),
      attributes: const {
        "fill": "currentColor",
        "role": "img",
        "aria-label": "Linux",
      },
      const [
        Component.element(
          tag: "title",
          children: [
            Component.text("Linux"),
          ],
        ),
        path(
          d: "M12 1.5c-3 0-4.3 2.3-4.3 5 0 2.3-.3 3.6-1.8 5.8C4.4 14.5 4 16.2 4 17.5c0 2.5 3.5 4 8 4s8-1.5 8-4c0-1.3-.4-3-1.9-5.2-1.5-2.2-1.8-3.5-1.8-5.8 0-2.7-1.3-5-4.3-5z",
          [],
        ),
        ellipse(
          cx: "12",
          cy: "15.5",
          rx: "4.3",
          ry: "5.2",
          attributes: {"fill": "#fff"},
          [],
        ),
        circle(
          cx: "10.3",
          cy: "6",
          r: "1.2",
          attributes: {"fill": "#fff"},
          [],
        ),
        circle(
          cx: "13.7",
          cy: "6",
          r: "1.2",
          attributes: {"fill": "#fff"},
          [],
        ),
        circle(
          cx: "10.5",
          cy: "6.2",
          r: "0.6",
          attributes: {"fill": "#000"},
          [],
        ),
        circle(
          cx: "13.5",
          cy: "6.2",
          r: "0.6",
          attributes: {"fill": "#000"},
          [],
        ),
        path(
          d: "M12 7.2l2.6 1.6L12 10.8 9.4 8.8z",
          attributes: {"fill": "#ffb23e"},
          [],
        ),
        path(
          d: "M3.2 19.5l3.6-2.6 3.4 4.2c-.6 1.6-2.2 1.6-3.6 1.1-1.6-.6-3.7-1-3.4-2.7zM20.8 19.5l-3.6-2.6-3.4 4.2c.6 1.6 2.2 1.6 3.6 1.1 1.6-.6 3.7-1 3.4-2.7z",
          attributes: {"fill": "#ffb23e"},
          [],
        ),
      ],
    );
  }
}

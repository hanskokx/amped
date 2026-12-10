import "package:amped_website/common/styles/colors.dart";
import "package:amped_website/common/styles/linear_gradient.dart";
import "package:amped_website/common/styles/motion.dart";
import "package:jaspr/dom.dart";
import "package:jaspr/jaspr.dart";

/// A station on the air, for decoration: rings spreading from a transmitter.
class OnAir extends StatelessComponent {
  const OnAir({super.key});

  /// Where each ring rests when nothing moves, and when its wave started.
  static const List<({double scale, double opacity, int delaySeconds})> _rings = [
    (scale: 0.55, opacity: 0.55, delaySeconds: 0),
    (scale: 0.775, opacity: 0.35, delaySeconds: -1),
    (scale: 1, opacity: 0.18, delaySeconds: -2),
  ];

  @override
  Component build(BuildContext context) {
    return div(
      attributes: const {"aria-hidden": "true"},
      styles: Styles(
        display: Display.grid,
        position: const Position.relative(),
        width: 100.percent,
        maxWidth: 260.px,
        aspectRatio: const AspectRatio(1),
        alignItems: AlignItems.center,
        justifyItems: JustifyItems.center,
        justifySelf: JustifySelf.center,
      ),
      [
        for (final ring in _rings)
          i(
            styles: Styles(
              position: const Position.absolute(top: Unit.zero, right: Unit.zero, bottom: Unit.zero, left: Unit.zero),
              border: Border.all(style: BorderStyle.solid, color: AppColors.accentSoft, width: 2.px),
              radius: BorderRadius.circular(50.percent),
              opacity: ring.opacity,
              animation: Animation(
                name: "broadcast",
                duration: const Duration(seconds: 3),
                curve: Curve.easeOut,
                delay: Duration(seconds: ring.delaySeconds),
              ),
              raw: {...Motion.infinite, "scale": "${ring.scale}"},
            ),
            const [],
          ),
        span(
          classes: "on-air-label",
          styles: Styles(
            display: Display.grid,
            width: 38.percent,
            aspectRatio: const AspectRatio(1),
            radius: BorderRadius.circular(50.percent),
            shadow: BoxShadow(
              offsetX: Unit.zero,
              offsetY: Unit.zero,
              blur: 40.px,
              color: const Color.rgba(139, 77, 255, 0.55),
            ),
            justifyContent: JustifyContent.center,
            alignContent: AlignContent.center,
            justifyItems: JustifyItems.center,
            gap: Gap.all(4.px),
            color: Colors.white,
            fontSize: 0.85.rem,
            fontWeight: FontWeight.w800,
            letterSpacing: 0.08.em,
            backgroundImage: LinearGradientStyle(angle: 135.deg, stops: [AppColors.hot, AppColors.accent]),
          ),
          const [Component.text("ON AIR")],
        ),
      ],
    );
  }

  @css
  static List<StyleRule> get styles => [
    css.keyframes("broadcast", {
      "from": const Styles(opacity: 0.75, raw: {"scale": "0.4"}),
      "to": const Styles(opacity: 0, raw: {"scale": "1"}),
    }),
    // A broadcast mast over the label: a dot sending waves both ways.
    css(".on-air-label::before").styles(
      content: "",
      width: 42.px,
      height: 42.px,
      backgroundColor: Color.currentColor,
      raw: {
        "mask":
            'url("data:image/svg+xml,%3Csvg xmlns=\'http://www.w3.org/2000/svg\' viewBox=\'0 0 24 24\' fill=\'none\' stroke=\'black\' stroke-width=\'1.8\' stroke-linecap=\'round\' stroke-linejoin=\'round\'%3E%3Ccircle cx=\'12\' cy=\'9\' r=\'2\' fill=\'black\'/%3E%3Cpath d=\'M8.5 12.5a5 5 0 0 1 0-7M15.5 5.5a5 5 0 0 1 0 7M5.7 15.3a9 9 0 0 1 0-12.6M18.3 2.7a9 9 0 0 1 0 12.6M12 11l-4 11M12 11l4 11M9.5 18h5\'/%3E%3C/svg%3E") center / contain no-repeat',
      },
    ),
  ];
}

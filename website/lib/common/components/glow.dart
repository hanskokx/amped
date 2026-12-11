import "package:amped_website/common/styles/layered_image.dart";
import "package:amped_website/common/styles/motion.dart";
import "package:amped_website/common/styles/radial_gradient.dart";
import "package:jaspr/dom.dart";
import "package:jaspr/jaspr.dart";

/// The purple and amber haze behind the top of the landing page, drifting
/// slowly.
class Glow extends StatelessComponent {
  const Glow({super.key});

  @override
  Component build(BuildContext context) {
    return div(
      styles: Styles(
        position: Position.absolute(top: (-180).px, left: 50.percent),
        zIndex: const ZIndex(-1),
        width: const Unit.expression("min(1200px, 100%)"),
        height: 900.px,
        pointerEvents: PointerEvents.none,
        animation: const Animation(
          name: "drift",
          duration: Duration(seconds: 14),
          curve: Curve.easeInOut,
          direction: AnimationDirection.alternate,
        ),
        transform: Transform.translate(x: (-50).percent),
        backgroundImage: const LayeredImageStyle([
          RadialGradientStyle(
            x: Unit.percent(30),
            y: Unit.percent(40),
            stops: [Color.rgba(139, 77, 255, 0.34), Colors.transparent],
          ),
          RadialGradientStyle(
            x: Unit.percent(74),
            y: Unit.percent(55),
            stops: [Color.rgba(255, 130, 50, 0.16), Colors.transparent],
          ),
        ]),
        raw: Motion.infinite,
      ),
      const [],
    );
  }

  @css
  static List<StyleRule> get styles => [
    css.keyframes("drift", {
      "to": Styles(
        transform: Transform.combine([
          Transform.translate(x: (-50).percent, y: 40.px),
          const Transform.scale(1.08),
        ]),
      ),
    }),
  ];
}

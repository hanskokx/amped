import "package:amped_website/common/styles/colors.dart";
import "package:amped_website/common/styles/linear_gradient.dart";
import "package:jaspr/dom.dart";
import "package:jaspr/jaspr.dart";

/// The words of a heading whose colors shift.
class Shine extends StatelessComponent {
  final String words;

  const Shine(this.words, {super.key});

  @override
  Component build(BuildContext context) {
    return span(
      classes: "shine",
      styles: Styles(
        display: Display.inlineBlock,
        animation: const Animation(
          name: "shine",
          duration: Duration(seconds: 7),
          curve: Curve.linear,
          direction: AnimationDirection.normal,
        ),
        color: Colors.transparent,
        backgroundImage: LinearGradientStyle(
          angle: 100.deg,
          stops: [
            AppColors.accentSoft,
            AppColors.hot,
            AppColors.accentSoft,
          ],
        ),
        backgroundSize: const BackgroundSize.sides(
          Unit.percent(200),
          Unit.percent(100),
        ),
        backgroundClip: BackgroundClip.text,
      ),
      [Component.text(words)],
    );
  }

  @css
  static List<StyleRule> get styles => [
    css.keyframes("shine", {
      "0%": const Styles(
        backgroundPosition: BackgroundPosition(
          offsetX: Unit.percent(0),
          offsetY: Unit.percent(50),
        ),
      ),
      "100%": const Styles(
        backgroundPosition: BackgroundPosition(
          offsetX: Unit.percent(200),
          offsetY: Unit.percent(50),
        ),
      ),
    }),
  ];
}

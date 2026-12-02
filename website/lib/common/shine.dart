import 'package:amped_website/common/image_style/linear_gradient_style.dart';
import 'package:amped_website/common/styles/colors.dart';
import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';

/// The words of a heading whose colors shift.
class Shine extends StatelessComponent {
  final String words;

  Shine(this.words, {super.key});

  @override
  Component build(BuildContext context) {
    return span(
      classes: 'shine',
      [Component.text(words)],
    );
  }

  @css
  static List<StyleRule> get styles => [
    css.keyframes('shine', {
      '0%': Styles(
        backgroundPosition: BackgroundPosition(
          offsetX: Unit.percent(0),
          offsetY: Unit.percent(50),
        ),
      ),
      '100%': Styles(
        backgroundPosition: BackgroundPosition(
          offsetX: Unit.percent(200),
          offsetY: Unit.percent(50),
        ),
      ),
    }),
    css('.shine').styles(
      display: Display.inlineBlock,
      animation: Animation(
        name: 'shine',
        duration: Duration(seconds: 7),
        curve: Curve.linear,
        direction: AnimationDirection.normal,
      ),
      color: Colors.transparent,
      backgroundImage: LinearGradientStyle(
        directionOrAngle: '100deg',
        stops: [
          AppColors.accentSoft.value,
          AppColors.hot.value,
          AppColors.accentSoft.value,
        ],
      ),
      backgroundSize: BackgroundSize.sides(
        Unit.percent(200),
        Unit.percent(100),
      ),
      backgroundClip: BackgroundClip.text,
    ),
  ];
}

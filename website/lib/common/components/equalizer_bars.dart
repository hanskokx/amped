import "package:amped_website/common/styles/colors.dart";
import "package:amped_website/common/styles/linear_gradient.dart";
import "package:amped_website/common/styles/motion.dart";
import "package:jaspr/dom.dart";
import "package:jaspr/jaspr.dart";

/// A little equalizer that dances while something around it is pointed at.
///
/// It rests as four bars of different heights. Whatever hosts it decides when
/// it plays, with [playWhen].
class EqualizerBars extends StatelessComponent {
  const EqualizerBars({super.key});

  static const List<double> _rest = [45, 90, 65, 30];
  static const List<int> _delays = [0, -500, -250, -600];

  @override
  Component build(BuildContext context) {
    return div(
      classes: "bars",
      attributes: const {"aria-hidden": "true"},
      styles: Styles(
        display: Display.flex,
        height: 22.px,
        alignItems: AlignItems.end,
        gap: Gap.all(3.px),
      ),
      [
        for (final height in _rest)
          i(
            styles: Styles(
              width: 5.px,
              height: height.percent,
              radius: BorderRadius.circular(2.px),
              backgroundImage: const LinearGradientStyle(stops: [AppColors.hot, AppColors.accent]),
            ),
            const [],
          ),
      ],
    );
  }

  /// Rules that make the bars inside whatever [host] selects dance while it
  /// matches, such as `.card:hover`.
  static List<StyleRule> playWhen(String host) => [
    for (final (n, delay) in _delays.indexed)
      css("$host .bars i:nth-child(${n + 1})").styles(
        animation: Animation(
          name: "equalizer-bounce",
          duration: const Duration(milliseconds: 700),
          curve: Curve.easeInOut,
          delay: Duration(milliseconds: delay),
          direction: AnimationDirection.alternate,
        ),
        raw: Motion.infinite,
      ),
  ];

  @css
  static List<StyleRule> get styles => [
    css.keyframes("equalizer-bounce", {
      "from": Styles(height: 20.percent),
      "to": Styles(height: 100.percent),
    }),
  ];
}

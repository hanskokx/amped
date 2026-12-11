import "package:amped_website/common/styles/colors.dart";
import "package:amped_website/common/styles/linear_gradient.dart";
import "package:jaspr/dom.dart";
import "package:jaspr/jaspr.dart";

/// The cover over a running picture that pauses it. All of it is the button,
/// so a tap anywhere pauses. Pointed at, the picture dims and a round button
/// shows; while it is paused the button stays, as a play button.
///
/// It fills whatever holds it, which must be positioned, and shows when that
/// is pointed at. [paused] is `aria-pressed`: something that doesn't rebuild
/// this keeps it up to date.
class PauseOverlay extends StatelessComponent {
  const PauseOverlay({this.paused = false, this.onClick, this.id, super.key});

  final bool paused;
  final VoidCallback? onClick;
  final String? id;

  static const Duration _fade = Duration(milliseconds: 250);

  @override
  Component build(BuildContext context) {
    return button(
      id: id,
      classes: "pause-overlay",
      type: ButtonType.button,
      attributes: {"aria-pressed": "$paused", "aria-label": "Pause the visualizer"},
      onClick: onClick,
      const [
        span(classes: "pause-button", attributes: {"aria-hidden": "true"}, [i([]), i([])]),
      ],
    );
  }

  @css
  static List<StyleRule> get styles => [
    css(".pause-overlay").styles(
      display: Display.flex,
      position: const Position.absolute(top: Unit.zero, right: Unit.zero, bottom: Unit.zero, left: Unit.zero),
      padding: Spacing.zero,
      border: Border.none,
      opacity: 0,
      backdropFilter: Filter.blur(8.px),
      cursor: Cursor.pointer,
      transition: const Transition("opacity", duration: _fade, curve: Curve.ease),
      justifyContent: JustifyContent.center,
      alignItems: AlignItems.center,
      backgroundColor: AppColors.background.withOpacity(0.45),
    ),
    // Shown while what holds it is pointed at, while it has the focus, and
    // for as long as it is paused.
    css(
      ':hover > .pause-overlay, .pause-overlay:focus-visible, .pause-overlay[aria-pressed="true"]',
    ).styles(opacity: 1),

    // The round button, colored like the equalizer bars.
    css(".pause-button").styles(
      display: Display.flex,
      width: 76.px,
      height: 76.px,
      radius: BorderRadius.circular(50.percent),
      shadow: BoxShadow(
        offsetX: Unit.zero,
        offsetY: 10.px,
        blur: 36.px,
        color: const Color.rgba(139, 77, 255, 0.55),
      ),
      transition: const Transition("transform", duration: _fade, curve: Curve.ease),
      justifyContent: JustifyContent.center,
      alignItems: AlignItems.center,
      gap: Gap.all(7.px),
      backgroundImage: LinearGradientStyle(angle: 135.deg, stops: [AppColors.hot, AppColors.accent]),
    ),
    css(".pause-overlay:hover .pause-button, .pause-overlay:focus-visible .pause-button").styles(
      transform: const Transform.scale(1.08),
    ),
    // Pause is two bars...
    css(".pause-button i").styles(
      width: 7.px,
      height: 26.px,
      radius: BorderRadius.circular(3.px),
      backgroundColor: Colors.white,
    ),
    // ...and play is a triangle cut from one.
    css('.pause-overlay[aria-pressed="true"] .pause-button i:first-child').styles(
      width: 24.px,
      height: 28.px,
      margin: Margin.only(left: 5.px),
      radius: const BorderRadius.circular(Unit.zero),
      raw: {"clip-path": "polygon(0 0, 100% 50%, 0 100%)"},
    ),
    css('.pause-overlay[aria-pressed="true"] .pause-button i:last-child').styles(display: Display.none),
  ];
}

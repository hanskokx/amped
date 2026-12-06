import 'package:amped_website/common/styles/colors.dart';
import 'package:amped_website/common/styles/linear_gradient.dart';
import 'package:amped_website/studio/classes.dart';
import 'package:amped_website/studio/styles/studio_colors.dart';
import 'package:jaspr/dom.dart';

/// Every slider in the studio: a thin track, filled up to the thumb (the
/// script keeps `--fill` at the slider's position), and a round thumb in the
/// same gradient as the pause button. Each engine has its own pseudo-elements,
/// and the rules for one are dropped whole by the other.
String _slider(String part) => ".${StudioClasses.root} input[type='range']$part";

const ImageStyle _fill = _FillImage();

final ImageStyle _thumbFill = LinearGradientStyle(angle: 135.deg, stops: [AppColors.hot, AppColors.accent]);

@css
List<StyleRule> get sliderStyles => [
  css(_slider('')).styles(
    height: 20.px,
    padding: Padding.zero,
    margin: Margin.zero,
    border: Border.none,
    appearance: Appearance.none,
    cursor: Cursor.pointer,
    backgroundColor: Colors.transparent,
  ),
  css(_slider(':disabled')).styles(opacity: 0.4, cursor: Cursor.defaultCursor),
  for (final track in ['::-webkit-slider-runnable-track', '::-moz-range-track'])
    css(_slider(track)).styles(
      height: 6.px,
      radius: BorderRadius.circular(3.px),
      backgroundImage: _fill,
    ),
  css(_slider('::-webkit-slider-thumb')).styles(
    width: 16.px,
    height: 16.px,
    margin: Margin.only(top: (-5).px),
    border: Border.none,
    radius: BorderRadius.circular(50.percent),
    appearance: Appearance.none,
    shadow: BoxShadow(color: Color.rgba(0, 0, 0, 0.5), offsetX: Unit.zero, offsetY: 1.px, blur: 4.px),
    backgroundImage: _thumbFill,
  ),
  css(_slider('::-moz-range-thumb')).styles(
    width: 16.px,
    height: 16.px,
    border: Border.none,
    radius: BorderRadius.circular(50.percent),
    shadow: BoxShadow(color: Color.rgba(0, 0, 0, 0.5), offsetX: Unit.zero, offsetY: 1.px, blur: 4.px),
    backgroundImage: _thumbFill,
  ),
];

class _FillImage implements ImageStyle {
  const _FillImage();

  @override
  String get value =>
      'linear-gradient(90deg, ${AppColors.accent.value} var(--fill, 50%), ${StudioColors.track.value} var(--fill, 50%))';
}

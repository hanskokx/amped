import 'package:amped_website/common/styles/colors.dart';
import 'package:amped_website/common/styles/fonts.dart';
import 'package:amped_website/studio/components/hint.dart';
import 'package:amped_website/studio/components/studio_button.dart';
import 'package:amped_website/studio/components/studio_icon.dart';
import 'package:amped_website/studio/styles/studio_colors.dart';
import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';

/// Why the preview stopped, in the screen's place. The script fills in the
/// parts and shows it.
class PreviewError extends StatelessComponent {
  const PreviewError({super.key});

  @override
  Component build(BuildContext context) {
    return div(
      id: 'studio-error',
      styles: Styles(
        position: Position.relative(),
        minHeight: 240.px,
        maxHeight: 80.vh,
        padding: Padding.all(18.px),
        overflow: Overflow.auto,
        backgroundColor: StudioColors.errorPanel,
      ),
      attributes: {'hidden': '', 'aria-live': 'polite'},
      [
        h2(
          id: 'studio-error-heading',
          styles: Styles(
            margin: Margin.zero,
            color: StudioColors.bad,
            fontSize: 1.15.rem,
          ),
          [],
        ),
        p(
          id: 'studio-error-where',
          styles: Styles(
            margin: Margin.only(top: 8.px, bottom: Unit.zero),
            color: AppColors.muted,
          ),
          [],
        ),
        p(
          id: 'studio-error-message',
          styles: Styles(
            margin: Margin.only(top: 8.px, bottom: Unit.zero),
            fontSize: 1.05.rem,
            fontWeight: FontWeight.w700,
            raw: {'overflow-wrap': 'anywhere'},
          ),
          [],
        ),
        pre(
          id: 'studio-error-excerpt',
          styles: Styles(
            padding: Padding.all(10.px),
            margin: Margin.only(top: 10.px, bottom: Unit.zero),
            radius: BorderRadius.circular(8.px),
            overflow: Overflow.only(x: Overflow.auto),
            fontFamily: Fonts.code,
            fontSize: 13.px,
            lineHeight: Unit.expression('1.5'),
            backgroundColor: StudioColors.code,
          ),
          [],
        ),
        p(
          id: 'studio-error-help',
          styles: Styles(
            margin: Margin.only(top: 8.px, bottom: Unit.zero),
            whiteSpace: WhiteSpace.preLine,
          ),
          [],
        ),
        Hint(
          '',
          id: 'studio-error-after',
          styles: Styles(
            margin: Margin.only(top: 8.px, bottom: Unit.zero),
          ),
        ),
        StudioButton('studio-go', 'Go to the line', icon: StudioIcon.goToLine, styles: _buttonStyles),
        StudioButton('studio-retry', 'Restart the preview', icon: StudioIcon.restart, styles: _buttonStyles),
      ],
    );
  }

  static final Styles _buttonStyles = Styles(margin: Margin.only(top: 14.px));
}

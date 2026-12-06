import 'package:amped_website/common/styles/colors.dart';
import 'package:amped_website/studio/classes.dart';
import 'package:amped_website/studio/components/button_row.dart';
import 'package:amped_website/studio/components/studio_button.dart';
import 'package:amped_website/studio/components/studio_icon.dart';
import 'package:amped_website/studio/editor/toolbar_button.dart';
import 'package:amped_website/studio/preview/preview_error.dart';
import 'package:amped_website/studio/styles/studio_colors.dart';
import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';

/// The preset running, and the buttons that run it. A preset's error takes
/// the screen's place until the code is fixed.
class PreviewPane extends StatelessComponent {
  const PreviewPane({super.key});

  static const String _stage = 'studio-stage';
  static const String _handle = 'studio-stage-handle';

  @override
  Component build(BuildContext context) {
    return section(
      id: 'studio-preview',
      styles: Styles(
        position: Position.relative(),
        minWidth: Unit.zero,
        padding: Padding.all(12.px),
        border: Border.all(color: AppColors.line, width: 1.px),
        radius: BorderRadius.circular(14.px),
        gridPlacement: GridPlacement.area('preview'),
        backgroundColor: AppColors.card,
      ),
      [
        div(id: _stage, [
          Component.element(
            tag: 'canvas',
            id: 'studio-canvas',
            styles: Styles(
              display: Display.block,
              position: Position.absolute(top: Unit.zero, left: Unit.zero, right: Unit.zero, bottom: Unit.zero),
              width: 100.percent,
              height: 100.percent,
            ),
            attributes: {'role': 'img', 'aria-label': 'The preset running'},
          ),
          const PreviewError(),
          const StudioButton(
            'studio-exit',
            'Exit fullscreen',
            icon: StudioIcon.exitFullscreen,
            attributes: {'hidden': ''},
          ),
        ]),
        p(
          id: 'studio-budget',
          styles: Styles(
            margin: Margin.only(top: 8.px, bottom: Unit.zero),
            color: AppColors.hot,
            fontSize: 0.85.rem,
          ),
          attributes: {'hidden': ''},
          [
            Component.text(
              'The shapes reached the drawing limit, 8 times the picture’s '
              'pixels, so the rest of this frame was left out, as Amped would.',
            ),
          ],
        ),
        ButtonRow(
          styles: Styles(
            margin: Margin.only(top: 10.px, bottom: Unit.zero),
          ),
          [
            const ToolbarButton(
              'studio-pause-button',
              'Pause',
              icon: StudioIcon.pause,
              pressedIcon: StudioIcon.play,
              attributes: {'aria-pressed': 'false'},
            ),
            const ToolbarButton('studio-restart', 'Restart', icon: StudioIcon.restart),
            const ToolbarButton(
              'studio-fullscreen',
              'Fullscreen',
              icon: StudioIcon.fullscreen,
              pressedIcon: StudioIcon.exitFullscreen,
              attributes: {'aria-pressed': 'false'},
            ),
            label(
              styles: Styles(
                display: Display.inlineFlex,
                alignItems: AlignItems.center,
                gap: Gap.all(6.px),
                fontSize: 0.9.rem,
              ),
              [
                input(id: 'studio-full-size', type: InputType.checkbox),
                Component.text(' Full resolution'),
              ],
            ),
            span(id: 'studio-stats', []),
          ],
        ),
        // Dragged to make the screen taller or shorter, where the panels begin.
        div(
          id: _handle,
          attributes: {
            'role': 'separator',
            'aria-orientation': 'horizontal',
            'aria-label': 'Resize the preview',
            'tabindex': '0',
          },
          [],
        ),
      ],
    );
  }

  @css
  static List<StyleRule> get styles => [
    css('#$_stage').styles(
      position: Position.relative(),
      aspectRatio: AspectRatio(16, 9),
      border: Border.all(color: AppColors.line, width: 1.px),
      radius: BorderRadius.circular(12.px),
      overflow: Overflow.hidden,
      backgroundColor: Colors.black,
    ),
    // An error takes as much room as it needs.
    css('#$_stage.${StudioClasses.stopped}').styles(
      minHeight: 240.px,
      aspectRatio: AspectRatio.auto,
      border: Border.all(color: StudioColors.bad, width: 1.px),
    ),
    css('#$_stage.${StudioClasses.resized}').styles(
      height: Unit.expression('var(--studio-stage-height)'),
      aspectRatio: AspectRatio.auto,
    ),
    css('#$_stage:fullscreen, #$_stage.${StudioClasses.maximized}').styles(
      aspectRatio: AspectRatio.auto,
      border: Border.none,
      radius: BorderRadius.circular(Unit.zero),
    ),
    // Where the browser has no fullscreen for part of a page, the stage
    // covers the window by itself.
    css('#$_stage.${StudioClasses.maximized}').styles(
      position: Position.fixed(top: Unit.zero, left: Unit.zero, right: Unit.zero, bottom: Unit.zero),
      zIndex: ZIndex(100),
    ),
    // The handle lies in the gap under the pane, with a grip of dots.
    css('#$_handle').styles(
      position: Position.absolute(bottom: (-16).px, left: Unit.zero, right: Unit.zero),
      height: 16.px,
      cursor: Cursor.rowResize,
      raw: {'touch-action': 'none'},
    ),
    // Pointed at, the band lights up as the other divider does.
    css('#$_handle::before').styles(
      position: Position.absolute(top: 3.px, right: Unit.zero, bottom: 3.px, left: Unit.zero),
      radius: BorderRadius.circular(5.px),
      raw: {'content': "''"},
    ),
    css('#$_handle:hover::before, #$_handle:focus-visible::before').styles(
      backgroundColor: AppColors.accent.withOpacity(0.45),
    ),
    css('#$_handle::after').styles(
      position: Position.absolute(top: Unit.expression('50%'), left: Unit.expression('50%')),
      width: 24.px,
      height: 8.px,
      margin: Margin.only(top: (-4).px, left: (-12).px),
      backgroundImage: _Dots(AppColors.muted),
      backgroundSize: BackgroundSize.sides(6.px, 4.px),
      raw: {'content': "''"},
    ),
    css('#$_handle:hover::after, #$_handle:focus-visible::after').styles(
      backgroundImage: _Dots(AppColors.text),
    ),
    css('#studio-exit').styles(
      position: Position.absolute(top: Unit.expression('max(10px, env(safe-area-inset-top))'), right: 10.px),
      opacity: 0.35,
    ),
    css('#studio-exit:hover, #studio-exit:focus-visible').styles(opacity: 1),
    css('#studio-stats').styles(
      margin: Margin.only(left: Unit.auto),
      color: AppColors.muted,
      fontSize: 0.8.rem,
      raw: {'font-variant-numeric': 'tabular-nums'},
    ),
    css.media(MediaQuery.all(maxWidth: 900.px), [
      css('#studio-stats').styles(
        margin: Margin.only(left: Unit.zero),
        flex: Flex(basis: 100.percent),
      ),
    ]),
  ];
}

/// Rows of dots that tile the handle's grip.
class _Dots implements ImageStyle {
  const _Dots(this.color);

  final Color color;

  @override
  String get value => 'radial-gradient(circle, ${color.value} 1px, transparent 1.6px)';
}

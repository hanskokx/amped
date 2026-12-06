import 'package:amped_website/studio/classes.dart';
import 'package:amped_website/studio/components/panel.dart';
import 'package:amped_website/studio/components/studio_button.dart';
import 'package:amped_website/studio/components/studio_icon.dart';
import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';

/// The preset's own controls, which the script makes from what the preset
/// asks for, besides the title that Amped shows over a visualizer.
///
/// A control is a class, because the script makes each one while it runs.
class SettingsPanel extends StatelessComponent {
  const SettingsPanel({super.key});

  @override
  Component build(BuildContext context) {
    return Panel(
      'Settings',
      action: StudioButton(
        'studio-defaults',
        'Reset',
        icon: StudioIcon.restart,
        styles: _resetStyles,
        // Nothing to reset until a setting changes; the script lifts this.
        attributes: {'disabled': '', 'title': 'Put every setting back to the preset’s default'},
      ),
      [
        div(id: 'studio-controls', []),
        div(
          classes: '${StudioClasses.control} ${StudioClasses.check}',
          [
            input(id: 'studio-title-switch', type: InputType.checkbox),
            label(htmlFor: 'studio-title-switch', [Component.text('Show song title')]),
          ],
        ),
        div(
          classes: StudioClasses.control,
          [
            label(htmlFor: 'studio-sample', [Component.text('Sample title')]),
            input(
              id: 'studio-sample',
              type: InputType.text,
              attributes: {'maxlength': '200'},
            ),
            const StudioButton('studio-replay', 'Show again', icon: StudioIcon.replay),
          ],
        ),
      ],
    );
  }

  /// A button that fits in the panel's heading.
  static final Styles _resetStyles = Styles(
    minHeight: 28.px,
    padding: Padding.symmetric(vertical: 2.px, horizontal: 10.px),
    fontSize: 0.8.rem,
  );

  @css
  static List<StyleRule> get styles => [
    css('.${StudioClasses.control}').styles(
      display: Display.grid,
      margin: Margin.only(bottom: 12.px),
      alignItems: AlignItems.center,
      gridTemplate: GridTemplate(
        columns: GridTracks([
          GridTrack(TrackSize.minmax(TrackSize(Unit.zero), TrackSize.fr(1))),
          GridTrack(TrackSize.auto),
        ]),
      ),
      gap: Gap(row: 4.px, column: 10.px),
      fontSize: 0.9.rem,
    ),
    css('.${StudioClasses.control} label').styles(
      gridPlacement: GridPlacement(columnStart: LinePlacement(1), columnEnd: LinePlacement(-1)),
    ),
    css(
      '.${StudioClasses.control} input[type=\'range\'], .${StudioClasses.control} input[type=\'text\']',
    ).styles(
      width: 100.percent,
      minWidth: Unit.zero,
    ),
    css('.${StudioClasses.control} .${StudioClasses.dropdown}').styles(
      gridPlacement: GridPlacement(columnStart: LinePlacement(1), columnEnd: LinePlacement(-1)),
    ),
    css(".${StudioClasses.control} input[type='color']").styles(
      width: 56.px,
      height: 34.px,
      padding: Padding.zero,
      border: Border.none,
      cursor: Cursor.pointer,
      backgroundColor: Color.unset,
    ),
    css('.${StudioClasses.control}.${StudioClasses.check}').styles(display: Display.flex),
    css('.${StudioClasses.control} output').styles(
      minWidth: Unit.expression('3ch'),
      textAlign: TextAlign.right,
      raw: {'font-variant-numeric': 'tabular-nums'},
    ),
  ];
}

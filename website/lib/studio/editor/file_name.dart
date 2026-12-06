import 'package:amped_website/common/styles/colors.dart';
import 'package:amped_website/studio/components/studio_icon.dart';
import 'package:amped_website/studio/editor/toolbar_button.dart';
import 'package:amped_website/studio/styles/studio_colors.dart';
import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';

/// The bar across the top of the editor that names the file: what it is
/// called without its extension, which a tap turns into a field to rename it
/// in, and the extension, which stays.
class FileName extends StatelessComponent {
  const FileName({super.key});

  @override
  Component build(BuildContext context) {
    return div(
      id: 'studio-filebar',
      [
        div(id: 'studio-filename', [
          img(src: '/images/preset-file.png', alt: '', width: 24, height: 24),
          button(
            id: 'studio-rename',
            type: ButtonType.button,
            attributes: {'aria-label': 'Rename the file', 'title': 'Rename'},
            [span(id: 'studio-name', [])],
          ),
          input(
            id: 'studio-name-input',
            type: InputType.text,
            attributes: {
              'hidden': '',
              'aria-label': 'File name',
              'autocomplete': 'off',
              'autocapitalize': 'off',
              'autocorrect': 'off',
              'maxlength': '60',
              'spellcheck': 'false',
            },
          ),
          span(id: 'studio-suffix', [Component.text('.ampvis')]),
        ]),
        const ToolbarButton('studio-download', 'Download', icon: StudioIcon.download),
        span(
          id: 'studio-unsaved',
          styles: Styles(color: AppColors.hot, fontSize: 0.85.rem),
          attributes: {'hidden': ''},
          [Component.text('• not saved')],
        ),
        div(
          id: 'studio-header-tools',
          styles: Styles(
            display: Display.flex,
            margin: Margin.only(left: Unit.auto),
            alignItems: AlignItems.center,
          ),
          [
            const ToolbarButton(
              'studio-reference-open',
              'Language reference',
              icon: StudioIcon.reference,
              atEnd: true,
              attributes: {'aria-expanded': 'false'},
            ),
            const ToolbarButton(
              'studio-expand',
              'Expand',
              icon: StudioIcon.expand,
              atEnd: true,
              pressedIcon: StudioIcon.collapse,
              attributes: {'aria-pressed': 'false'},
            ),
          ],
        ),
      ],
    );
  }

  @css
  static List<StyleRule> get styles => [
    css('#studio-filebar').styles(
      display: Display.flex,
      padding: Padding.symmetric(horizontal: 10.px, vertical: 8.px),
      margin: Margin.zero,
      border: Border.only(
        bottom: BorderSide(color: AppColors.line, width: 1.px),
      ),
      radius: BorderRadius.only(topLeft: Radius.circular(11.px), topRight: Radius.circular(11.px)),
      alignItems: AlignItems.center,
      gap: Gap.all(12.px),
      backgroundColor: AppColors.card,
    ),
    css('#studio-filename').styles(
      display: Display.flex,
      minWidth: Unit.zero,
      alignItems: AlignItems.baseline,
      fontSize: 0.95.rem,
    ),
    css('#studio-filename img').styles(
      margin: Margin.only(right: 4.px),
      flex: Flex(shrink: 0),
      alignSelf: AlignSelf.center,
    ),
    css('#studio-rename').styles(
      padding: Padding.symmetric(horizontal: 6.px, vertical: 3.px),
      border: Border.none,
      radius: BorderRadius.circular(6.px),
      cursor: Cursor.text,
      color: AppColors.text,
      fontSize: 0.95.rem,
      backgroundColor: Colors.transparent,
    ),
    css('#studio-rename:hover, #studio-rename:focus-visible').styles(backgroundColor: StudioColors.controlHover),
    css('#studio-name').styles(
      textDecoration: TextDecoration(
        line: TextDecorationLine.underline,
        color: AppColors.accentSoftest,
        style: TextDecorationStyle.dashed,
        thickness: TextDecorationThickness.value(1.px),
      ),
      raw: {'text-underline-offset': '4px', 'overflow-wrap': 'anywhere'},
    ),
    css('#studio-suffix').styles(color: AppColors.muted),
    css('#studio-name-input').styles(
      minWidth: Unit.expression('4ch'),
      padding: Padding.symmetric(horizontal: 6.px, vertical: 3.px),
      border: Border.all(color: AppColors.accent, width: 1.px),
      radius: BorderRadius.circular(6.px),
      color: AppColors.text,
      fontSize: 0.95.rem,
      backgroundColor: StudioColors.control,
      raw: {'font-family': 'inherit', 'outline': 'none', 'box-sizing': 'content-box'},
    ),
  ];
}

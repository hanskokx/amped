import 'package:amped_website/common/styles/colors.dart';
import 'package:amped_website/common/styles/fonts.dart';
import 'package:amped_website/studio/components/studio_button.dart';
import 'package:amped_website/studio/data/reference_document.dart';
import 'package:amped_website/studio/styles/studio_colors.dart';
import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';

/// The preset language's reference, in a drawer beside the page. The text is
/// the file the engine is documented in, as HTML made when the page is
/// generated; its elements are the ones Markdown makes, so they are styled
/// by where they sit, not one by one.
class LanguageReference extends StatelessComponent {
  const LanguageReference({super.key});

  static const String _text = 'studio-reference-text';

  @override
  Component build(BuildContext context) {
    return aside(
      id: 'studio-reference',
      styles: Styles(
        position: Position.fixed(top: Unit.zero, right: Unit.zero, bottom: Unit.zero),
        zIndex: ZIndex(50),
        width: Unit.expression('min(680px, 100%)'),
        padding: Padding.only(top: Unit.zero, right: 22.px, bottom: 40.px, left: 22.px),
        border: Border.only(
          left: BorderSide.solid(color: StudioColors.overlayLine, width: 1.px),
        ),
        overflow: Overflow.auto,
        shadow: BoxShadow(
          color: Color.rgba(0, 0, 0, 0.55),
          offsetX: (-30).px,
          offsetY: Unit.zero,
          blur: 60.px,
        ),
        backgroundColor: StudioColors.panel,
        raw: {'overscroll-behavior': 'contain'},
      ),
      attributes: {'hidden': '', 'aria-label': 'Language reference'},
      [
        const StudioButton('studio-reference-close', 'Close'),
        div(id: _text, [RawText(ReferenceDocument.html())]),
      ],
    );
  }

  @css
  static List<StyleRule> get styles => [
    css('#studio-reference-close').styles(
      position: Position.sticky(top: 10.px),
      margin: Margin.only(top: 10.px),
      raw: {'float': 'right'},
    ),
    css('#$_text').styles(fontSize: 0.93.rem),
    css('#$_text h1').styles(
      margin: Margin.zero,
      fontSize: 1.35.rem,
      letterSpacing: (-0.02).em,
      lineHeight: Unit.expression('1.2'),
    ),
    css('#$_text h2').styles(
      margin: Margin.only(top: 32.px),
      fontSize: 1.2.rem,
    ),
    css('#$_text nav').styles(
      padding: Padding.only(top: 4.px, right: 18.px, bottom: 8.px, left: 18.px),
      margin: Margin.only(top: 24.px),
      border: Border.all(color: AppColors.line, width: 1.px),
      radius: BorderRadius.circular(12.px),
    ),
    css('#$_text nav h2').styles(margin: Margin.only(top: 12.px)),
    css('#$_text nav ul').styles(
      padding: Padding.only(left: 1.2.em),
      lineHeight: Unit.expression('1.7'),
    ),
    // The sections in two columns, where the panel has room.
    css('#$_text nav > ul').styles(raw: {'columns': '2 220px'}),
    css('#$_text nav li').styles(raw: {'break-inside': 'avoid'}),
    css('#$_text nav a').styles(color: AppColors.accentSoft),
    css('#$_text pre').styles(
      padding: Padding.all(12.px),
      radius: BorderRadius.circular(10.px),
      overflow: Overflow.only(x: Overflow.auto),
      fontFamily: Fonts.code,
      fontSize: 12.5.px,
      lineHeight: Unit.expression('1.55'),
      backgroundColor: StudioColors.code,
    ),
    css('#$_text code').styles(
      fontFamily: Fonts.code,
      fontSize: 0.92.em,
    ),
    css('#$_text table').styles(
      display: Display.block,
      overflow: Overflow.only(x: Overflow.auto),
      raw: {'border-collapse': 'collapse'},
    ),
    css('#$_text th, #$_text td').styles(
      padding: Padding.symmetric(vertical: 5.px, horizontal: 10.px),
      border: Border.all(color: AppColors.line, width: 1.px),
      textAlign: TextAlign.left,
      raw: {'vertical-align': 'top'},
    ),
  ];
}

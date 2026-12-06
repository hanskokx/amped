import 'package:amped_website/common/styles/colors.dart';
import 'package:amped_website/common/styles/fonts.dart';
import 'package:amped_website/common/styles/linear_gradient.dart';
import 'package:amped_website/studio/classes.dart';
import 'package:amped_website/studio/editor/editor_actions.dart';
import 'package:amped_website/studio/editor/file_name.dart';
import 'package:amped_website/studio/styles/studio_colors.dart';
import 'package:amped_website/studio/styles/syntax_colors.dart';
import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';

/// The preset's code, with line numbers beside it and colors in it.
///
/// The code is in a text box that has no color of its own. Under it lies a
/// copy of the same text that the script colors, and beside it the numbers of
/// its lines. They are one box, which the script keeps scrolled together.
///
/// Its looks are in a stylesheet because the script writes the colored copy
/// and the numbers itself, and because the text's size and line height change
/// together on a touch screen.
class CodeEditor extends StatelessComponent {
  const CodeEditor({required this.presets, super.key});

  /// The presets Amped comes with, as (file, name).
  final List<(String, String)> presets;

  static const String _pane = 'studio-editor';

  /// The toolbar buttons are the editor's and the preview's, so their looks
  /// are the page's.
  static const String _root = '.${StudioClasses.root}';
  static const String _box = 'studio-code-box';
  static const String _gutter = 'studio-gutter';
  static const String _text = 'studio-text';

  /// A tint laid over a button's solid color, so that a lit button still
  /// hides what its label slides over.
  static final ImageStyle _lit = LinearGradientStyle(stops: [StudioColors.controlOn, StudioColors.controlOn]);

  static const Duration _labelSlide = Duration(milliseconds: 180);

  /// The height of a line of code.
  static const double _lineHeight = 20;
  static const double _touchLineHeight = 24;

  @override
  Component build(BuildContext context) {
    return section(
      id: _pane,
      [
        const FileName(),
        EditorActions(presets: presets),
        div(id: _box, [
          div(
            id: _gutter,
            attributes: {'aria-hidden': 'true'},
            [div(id: 'studio-numbers', [])],
          ),
          div(id: _text, [
            pre(id: 'studio-colored', attributes: {'aria-hidden': 'true'}, []),
            textarea(
              id: 'studio-code',
              spellCheck: SpellCheck.isFalse,
              attributes: {
                'wrap': 'off',
                'aria-label': 'Preset code',
                'aria-describedby': 'studio-status',
                'autocomplete': 'off',
                'autocapitalize': 'off',
                'autocorrect': 'off',
              },
              [],
            ),
          ]),
        ]),
        div(
          id: 'studio-editor-footer',
          styles: Styles(
            display: Display.flex,
            flexWrap: FlexWrap.wrap,
            justifyContent: JustifyContent.spaceBetween,
            gap: Gap(row: 2.px, column: 16.px),
          ),
          [
            p(
              id: 'studio-status',
              styles: Styles(margin: Margin.zero, fontSize: 0.85.rem),
              [],
            ),
            div(
              styles: Styles(
                display: Display.flex,
                flexWrap: FlexWrap.wrap,
                alignItems: AlignItems.center,
                gap: Gap(row: 2.px, column: 16.px),
              ),
              [
                label(
                  styles: Styles(
                    display: Display.inlineFlex,
                    alignItems: AlignItems.center,
                    gap: Gap.all(6.px),
                    color: AppColors.muted,
                    fontSize: 0.85.rem,
                  ),
                  [
                    input(id: 'studio-wrap', type: InputType.checkbox),
                    Component.text('Word wrap'),
                  ],
                ),
              ],
            ),
          ],
        ),
      ],
    );
  }

  /// The text of the code, the copy under it and the numbers: all in one
  /// size, so that they line up.
  static Styles _codeText({required double size, required double lineHeight}) => Styles(
    fontFamily: Fonts.code,
    fontSize: size.px,
    fontWeight: FontWeight.w400,
    letterSpacing: Unit.zero,
    lineHeight: lineHeight.px,
    raw: {'font-variant-ligatures': 'none', 'tab-size': '2'},
  );

  @css
  static List<StyleRule> get styles => [
    // The editor's outline holds everything of the editor: a toolbar across
    // the top, the code, and a bar across the bottom. The outline doesn't
    // clip, so that a toolbar button's label may reach out of it.
    css('#studio-actions, #studio-editor-footer').styles(
      padding: Padding.symmetric(horizontal: 10.px, vertical: 8.px),
      margin: Margin.zero,
      backgroundColor: AppColors.card,
    ),
    css('#studio-actions').styles(
      position: Position.relative(),
      border: Border.only(
        bottom: BorderSide(color: AppColors.line, width: 1.px),
      ),
    ),
    css('#studio-editor-footer').styles(
      border: Border.only(
        top: BorderSide(color: AppColors.line, width: 1.px),
      ),
      radius: BorderRadius.only(bottomLeft: Radius.circular(11.px), bottomRight: Radius.circular(11.px)),
    ),
    // The menu of built-in presets hangs from the bar under its button, which
    // the script puts it beneath.
    css('#studio-presets-menu').styles(
      // Level with the foot of the button, whose cell fills the bar but for
      // its padding.
      position: Position.absolute(top: 46.px),
      zIndex: ZIndex(1),
      minWidth: 12.rem,
      maxWidth: Unit.expression('calc(100% - 20px)'),
      radius: BorderRadius.only(
        topLeft: Radius.circular(12.px),
        topRight: Radius.circular(Unit.zero),
        bottomLeft: Radius.circular(12.px),
        bottomRight: Radius.circular(12.px),
      ),
    ),
    // Where the button ends and the menu goes on, the outline bends away
    // from the button into the menu's top edge, as the drawer's does at its
    // tab. The script says how wide the button is.
    css('#studio-presets-menu::before').styles(
      position: Position.absolute(top: (-15).px, right: Unit.expression('calc(var(--studio-attach, 0px) - 9px)')),
      width: 24.px,
      height: 15.px,
      backgroundImage: _MenuFlare(),
      raw: {'content': '""'},
    ),
    // Each button has a cell of its icon's size, in which it stands apart
    // from what is beside it: pointed at, it widens over that.
    css('.${StudioClasses.tool}').styles(
      display: Display.block,
      position: Position.relative(),
      width: 38.px,
      height: 38.px,
      flex: Flex(shrink: 0),
    ),
    css('$_root .${StudioClasses.tool} button').styles(
      position: Position.absolute(top: Unit.zero, left: Unit.zero),
      zIndex: ZIndex(1),
      height: 100.percent,
      minWidth: 100.percent,
      padding: Padding.symmetric(horizontal: 9.px),
      border: Border.all(color: Colors.transparent, width: 1.px),
      overflow: Overflow.hidden,
      gap: Gap.all(Unit.zero),
      whiteSpace: WhiteSpace.noWrap,
      backgroundColor: Colors.transparent,
    ),
    css('$_root .${StudioClasses.tool} button span').styles(
      maxWidth: Unit.zero,
      margin: Margin.only(left: Unit.zero),
      opacity: 0,
      transition: Transition.combine([
        Transition('max-width', duration: _labelSlide, curve: Curve.ease),
        Transition('margin', duration: _labelSlide, curve: Curve.ease),
        Transition('opacity', duration: _labelSlide, curve: Curve.ease),
      ]),
      raw: {'display': 'block', 'overflow': 'hidden'},
    ),
    css(
      '$_root .${StudioClasses.tool} button:hover:not(:disabled), '
      '$_root .${StudioClasses.tool} button:focus-visible',
    ).styles(
      zIndex: ZIndex(2),
      border: Border.all(color: AppColors.accentSoft, width: 1.px),
      backgroundColor: StudioColors.control,
    ),
    css(
      '$_root .${StudioClasses.tool} button:hover:not(:disabled) span, '
      '$_root .${StudioClasses.tool} button:focus-visible span',
    ).styles(
      maxWidth: 12.em,
      margin: Margin.only(left: 8.px),
      opacity: 1,
    ),
    // The last button is at the right end, and its label goes the other way.
    css('.${StudioClasses.toolEnd}').styles(margin: Margin.only(left: Unit.auto)),
    css('$_root .${StudioClasses.toolEnd} button').styles(
      position: Position.absolute(top: Unit.zero, left: Unit.auto, right: Unit.zero),
      flexDirection: FlexDirection.rowReverse,
    ),
    css(
      '$_root .${StudioClasses.toolEnd} button:hover:not(:disabled) span, '
      '$_root .${StudioClasses.toolEnd} button:focus-visible span',
    ).styles(
      margin: Margin.only(right: 8.px, left: Unit.zero),
    ),
    // The menu is open: its button stays out, and runs on into the menu.
    css("#$_pane #studio-library[aria-expanded='true']").styles(
      zIndex: ZIndex(3),
      height: Unit.expression('calc(100% + 2px)'),
      border: Border.only(
        top: BorderSide(color: AppColors.accentSoft, width: 1.px),
        right: BorderSide(color: AppColors.accentSoft, width: 1.px),
        left: BorderSide(color: AppColors.accentSoft, width: 1.px),
        bottom: BorderSide.none(),
      ),
      radius: BorderRadius.only(
        topLeft: Radius.circular(9.px),
        topRight: Radius.circular(9.px),
        bottomLeft: Radius.circular(Unit.zero),
        bottomRight: Radius.circular(Unit.zero),
      ),
      backgroundColor: StudioColors.menuOpen,
      // Where the menu bends away from the button, the button's own outline
      // ends: the bend's outline goes on from it.
      raw: {
        'background-image': 'none',
        'clip-path': 'polygon(0 0, 100% 0, 100% 100%, 3px 100%, 3px calc(100% - 15px), 0 calc(100% - 15px))',
      },
    ),
    css("#$_pane #studio-library[aria-expanded='true'] span").styles(
      maxWidth: 12.em,
      margin: Margin.only(right: 8.px, left: Unit.zero),
      opacity: 1,
    ),
    // The reference is open, or there is something to save: lit.
    css(
      "$_root .${StudioClasses.tool} button[aria-expanded='true'], "
      "$_root .${StudioClasses.tool} button[aria-pressed='true']",
    ).styles(
      border: Border.all(color: AppColors.accentSoft, width: 1.px),
      backgroundColor: StudioColors.control,
      backgroundImage: _lit,
    ),
    css('#$_pane').styles(
      display: Display.flex,
      position: Position.sticky(top: Unit.expression('calc(var(--header-height, 0px) + 12px)')),
      height: Unit.expression('calc(100dvh - var(--header-height, 0px) - 24px)'),
      minHeight: 420.px,
      border: Border.all(color: AppColors.line, width: 1.px),
      radius: BorderRadius.circular(12.px),
      flexDirection: FlexDirection.column,
      gridPlacement: GridPlacement.area('editor'),
      backgroundColor: StudioColors.code,
    ),
    css('#$_box').styles(
      display: Display.flex,
      minHeight: Unit.zero,
      overflow: Overflow.hidden,
      flex: Flex(grow: 1),
      backgroundColor: StudioColors.code,
    ),
    css('#$_pane:focus-within').styles(
      border: Border.all(color: AppColors.accent, width: 1.px),
    ),
    css('#$_gutter, #studio-colored, #studio-code').combine(_codeText(size: 13, lineHeight: _lineHeight)),
    css('#$_gutter').styles(
      minWidth: 3.4.em,
      border: Border.only(
        right: BorderSide.solid(color: AppColors.line, width: 1.px),
      ),
      overflow: Overflow.hidden,
      userSelect: UserSelect.none,
      flex: Flex(grow: 0, shrink: 0),
      color: StudioColors.lineNumber,
      textAlign: TextAlign.right,
    ),
    css('#studio-numbers').styles(
      padding: Padding.only(top: 10.px, right: 8.px, bottom: 40.px, left: 8.px),
    ),
    css('#studio-numbers .${StudioClasses.bad}').styles(
      color: StudioColors.onBad,
      backgroundColor: StudioColors.bad,
    ),
    css('#$_text').styles(
      position: Position.relative(),
      minWidth: Unit.zero,
      overflow: Overflow.hidden,
      flex: Flex(grow: 1),
    ),
    // The colored copy lies exactly under the text box's clear letters.
    css('#studio-colored, #studio-code').styles(
      position: Position.absolute(top: Unit.zero, left: Unit.zero),
      padding: Padding.symmetric(vertical: 10.px, horizontal: 12.px),
      margin: Margin.zero,
      whiteSpace: WhiteSpace.pre,
    ),
    css('#studio-colored').styles(
      minWidth: 100.percent,
      pointerEvents: PointerEvents.none,
      color: AppColors.text,
    ),
    css('#studio-code').styles(
      width: 100.percent,
      height: 100.percent,
      border: Border.none,
      outline: Outline.unset,
      overflow: Overflow.auto,
      color: Colors.transparent,
      backgroundColor: Colors.transparent,
      // No typed `resize` or `caret-color`.
      raw: {'resize': 'none', 'caret-color': StudioColors.caret.value},
    ),
    css('#studio-code::selection').styles(
      color: Colors.transparent,
      backgroundColor: StudioColors.selection,
    ),
    // The script says whether the code loads, in color.
    css('#studio-status').styles(color: AppColors.muted),
    css('#studio-status.${StudioClasses.warning}').styles(color: AppColors.hot),
    css('#studio-status.${StudioClasses.failed}').styles(
      color: StudioColors.bad,
      fontWeight: FontWeight.w700,
    ),
    css('.${StudioClasses.line}').styles(minHeight: _lineHeight.px),
    css('.${StudioClasses.line}.${StudioClasses.bad}').styles(
      width: Unit.maxContent,
      minWidth: Unit.expression('calc(100% + 24px)'),
      padding: Padding.symmetric(horizontal: 12.px),
      margin: Margin.symmetric(horizontal: (-12).px),
      backgroundColor: StudioColors.errorLine,
    ),
    // Wrapped: the text breaks at the box's edge, the same way in the text
    // box and in its colored copy, and a line is as tall as its rows.
    css('#$_box.${StudioClasses.wrapped} #studio-colored, #$_box.${StudioClasses.wrapped} #studio-code').styles(
      whiteSpace: WhiteSpace.preWrap,
      raw: {'overflow-wrap': 'break-word', 'scrollbar-gutter': 'stable'},
    ),
    css('#$_box.${StudioClasses.wrapped} #studio-colored').styles(width: 100.percent),
    css('#$_box.${StudioClasses.wrapped} .${StudioClasses.line}.${StudioClasses.bad}').styles(
      width: Unit.auto,
      minWidth: Unit.zero,
    ),
    css('.${StudioClasses.line} mark').styles(
      shadow: BoxShadow(offsetX: Unit.zero, offsetY: 2.px, color: StudioColors.bad),
      color: Color.inherit,
      backgroundColor: StudioColors.errorMark,
    ),
    for (final MapEntry(:key, :value) in SyntaxColors.byKind.entries)
      css('.${StudioClasses.tokenPrefix}${key.name}').styles(color: value),

    // Stacked: the preview, then the code, then the sound and settings.
    css.media(MediaQuery.all(maxWidth: 900.px), [
      css('#$_pane').styles(
        position: Position.static,
        height: Unit.expression('70dvh'),
        minHeight: 360.px,
      ),
    ]),
    // Phones zoom in on a text box with small text when it is touched.
    css.media(MediaQuery.raw('(pointer: coarse)'), [
      css('#$_gutter, #studio-colored, #studio-code').combine(_codeText(size: 16, lineHeight: _touchLineHeight)),
      css('.${StudioClasses.line}').styles(minHeight: _touchLineHeight.px),
    ]),
  ];
}

/// A quarter turn of the menu's outline, bending away from its button, which
/// is at the menu's right end.
class _MenuFlare implements ImageStyle {
  const _MenuFlare();

  @override
  String get value {
    final line = AppColors.accentSoft.value;
    final fill = StudioColors.menuOpen.value;
    return 'radial-gradient(circle at 0 0, transparent 14px, $line 14px, $line 15px, $fill 15px)';
  }
}

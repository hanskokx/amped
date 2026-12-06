import 'package:amped_website/common/styles/colors.dart';
import 'package:amped_website/studio/classes.dart';
import 'package:amped_website/studio/styles/studio_colors.dart';
import 'package:jaspr/dom.dart';

/// How the studio's buttons, menus and fields look. They are in a stylesheet
/// because the script makes some of them while it runs, and because the
/// state of each (pointed at, switched on, unavailable) is theirs to show.
String _inStudio(List<String> selectors) =>
    [for (final selector in selectors) '.${StudioClasses.root} $selector'].join(', ');

@css
List<StyleRule> get studioStyles => [
  // Whatever the script hides with `hidden` must stay hidden, whatever
  // display its styles give it. `!important` has no typed form.
  css(_inStudio(['[hidden]'])).styles(raw: {'display': 'none !important'}),
  // A button's icon and its label, side by side.
  css(_inStudio(['button'])).styles(
    display: Display.inlineFlex,
    justifyContent: JustifyContent.center,
    alignItems: AlignItems.center,
    gap: Gap.all(8.px),
  ),
  // A toggle button shows the icon for the state it is in.
  css(
    _inStudio([
      "button[aria-pressed='false'] svg[data-when='pressed']",
      "button[aria-pressed='true'] svg[data-when='unpressed']",
    ]),
  ).styles(display: Display.none),
  css(_inStudio(['button', "input[type='text']"])).styles(
    minHeight: 36.px,
    padding: Padding.symmetric(vertical: 6.px, horizontal: 14.px),
    border: Border.all(color: StudioColors.controlLine, width: 1.px),
    radius: BorderRadius.circular(9.px),
    color: AppColors.text,
    fontFamily: FontFamily.inherit,
    fontSize: 0.9.rem,
    fontWeight: FontWeight.inherit,
    lineHeight: Unit.inherit,
    backgroundColor: StudioColors.control,
  ),
  css(_inStudio(['button'])).styles(cursor: Cursor.pointer),
  // A field to type in is sunk into the page, where a button stands out of it.
  css(_inStudio(["input[type='text']"])).styles(
    border: Border.all(color: StudioColors.fieldLine, width: 1.px),
    shadow: BoxShadow.inset(offsetX: Unit.zero, offsetY: 2.px, blur: 6.px, color: Color.rgba(0, 0, 0, 0.5)),
    cursor: Cursor.text,
    backgroundColor: StudioColors.code,
  ),
  css(_inStudio(["input[type='text']:focus"])).styles(
    border: Border.all(color: AppColors.accentSoft, width: 1.px),
  ),
  css(_inStudio(['button:hover:not(:disabled)'])).styles(
    border: Border.all(color: AppColors.accentSoft, width: 1.px),
    backgroundColor: StudioColors.controlHover,
  ),
  css(_inStudio(['button:disabled'])).styles(
    opacity: 0.45,
    cursor: Cursor.defaultCursor,
  ),
  css(_inStudio(["button[aria-pressed='true']", "button[aria-expanded='true']"])).styles(
    border: Border.all(color: AppColors.accentSoft, width: 1.px),
    backgroundColor: StudioColors.controlOn,
  ),
  css(_inStudio([':focus-visible'])).styles(
    outline: Outline(
      color: AppColors.hot,
      style: OutlineStyle.solid,
      width: OutlineWidth(2.px),
      offset: 2.px,
    ),
  ),
  // There is no typed `accent-color`.
  css(_inStudio(["input[type='range']", "input[type='checkbox']"])).styles(
    raw: {'accent-color': AppColors.accent.value},
  ),
];

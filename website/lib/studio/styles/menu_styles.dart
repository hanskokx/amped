import 'package:amped_website/common/styles/colors.dart';
import 'package:amped_website/common/styles/linear_gradient.dart';
import 'package:amped_website/studio/classes.dart';
import 'package:amped_website/studio/styles/studio_colors.dart';
import 'package:jaspr/dom.dart';

/// Dropdowns, wherever the studio has one: a button that opens a list under
/// it, and runs on into the list.
///
/// The button is a [StudioClasses.dropdownTrigger] in a [StudioClasses.dropdown],
/// which also holds the list, a [StudioClasses.menu]. A list that hangs from
/// a button of another kind (a toolbar's) is a [StudioClasses.menu] too, and
/// only places itself.
String _menu(String rest) => '.${StudioClasses.root} .${StudioClasses.menu}$rest';

/// The mark of an item whose `aria-checked` is [state].
String _chosen(String state) => " button[aria-checked='$state'] svg[data-when='checked']";

String _trigger(String rest) => '.${StudioClasses.root} .${StudioClasses.dropdownTrigger}$rest';

/// The list: the color of the button it hangs from, then at once the color
/// of a menu at rest, so that the items are on dark.
final ImageStyle _fade = LinearGradientStyle(
  stops: [StudioColors.menuOpen, StudioColors.dialog],
  positions: [Unit.zero, 6.px],
);

@css
List<StyleRule> get menuStyles => [
  css(_menu('')).styles(
    display: Display.flex,
    zIndex: ZIndex(5),
    padding: Padding.all(6.px),
    border: Border.all(color: AppColors.accentSoft, width: 1.px),
    shadow: BoxShadow(offsetX: Unit.zero, offsetY: 10.px, blur: 30.px, color: Color.rgba(0, 0, 0, 0.5)),
    flexDirection: FlexDirection.column,
    gap: Gap.all(2.px),
    backgroundColor: StudioColors.dialog,
    backgroundImage: _fade,
  ),
  css(_menu(' button')).styles(
    display: Display.flex,
    padding: Padding.symmetric(horizontal: 9.px, vertical: 7.px),
    border: Border.all(color: Colors.transparent, width: 1.px),
    radius: BorderRadius.circular(8.px),
    cursor: Cursor.pointer,
    justifyContent: JustifyContent.start,
    color: AppColors.text,
    textAlign: TextAlign.left,
    backgroundColor: Colors.transparent,
  ),
  css('${_menu(' button:hover:not(:disabled)')}, ${_menu(' button:focus-visible')}').styles(
    border: Border.all(color: Colors.transparent, width: 1.px),
    backgroundColor: StudioColors.controlHover,
  ),
  css(_menu(" button[aria-checked='true']")).styles(
    color: AppColors.accentSoft,
    backgroundColor: Color.rgba(255, 255, 255, 0.08),
  ),
  // The mark of the chosen item, on its right: solid, or dashed for one that
  // is chosen but has been changed.
  css(_menu(" button svg[data-when='checked']")).styles(
    display: Display.none,
    margin: Margin.only(left: Unit.auto),
    flex: Flex(shrink: 0),
  ),
  css('${_menu(_chosen('true'))}, ${_menu(_chosen('mixed'))}').styles(display: Display.block),
  css(_menu(_chosen('mixed'))).styles(
    raw: {'stroke-dasharray': '3 3'},
  ),
  css(_menu(" [role='separator']")).styles(
    height: 1.px,
    margin: Margin.symmetric(vertical: 4.px, horizontal: 6.px),
    backgroundColor: StudioColors.overlayLine,
  ),
  // A dropdown: the button as wide as its room, and the list under it.
  css('.${StudioClasses.dropdown}').styles(position: Position.relative()),
  css(_trigger('')).styles(
    display: Display.flex,
    width: 100.percent,
    justifyContent: JustifyContent.spaceBetween,
    alignItems: AlignItems.center,
  ),
  css(_trigger(":not([hidden])")).styles(textAlign: TextAlign.left),
  css(_trigger("[aria-expanded='true']")).styles(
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
  ),
  css('.${StudioClasses.dropdown} > .${StudioClasses.menu}').styles(
    position: Position.absolute(top: 100.percent, right: Unit.zero, left: Unit.zero),
    border: Border.only(
      right: BorderSide(color: AppColors.accentSoft, width: 1.px),
      bottom: BorderSide(color: AppColors.accentSoft, width: 1.px),
      left: BorderSide(color: AppColors.accentSoft, width: 1.px),
    ),
    radius: BorderRadius.only(
      topLeft: Radius.circular(Unit.zero),
      topRight: Radius.circular(Unit.zero),
      bottomLeft: Radius.circular(9.px),
      bottomRight: Radius.circular(9.px),
    ),
  ),
];

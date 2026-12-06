import 'package:amped_website/common/styles/colors.dart';
import 'package:amped_website/studio/classes.dart';
import 'package:jaspr/dom.dart';

/// The studio filling the page: the site's header and footer out of the way
/// and little space at the sides. The editor takes the height and shares the
/// width with the preview, at a divider the user drags. The sound and the
/// settings are a drawer, slid in from the left edge by a tab. Only where the
/// screen is wide enough for the editor and the preview side by side.
String _expanded(String selector) => 'html.${StudioClasses.expanded} $selector';

/// The drawer's outline: the page's faint line as it looks over the drawer's
/// color, but solid. The drawer, its tab and the curves between them overlap
/// at their edges, where a see-through line would show up brighter.
const Color _outline = Color.rgb(36, 33, 43);

/// A quarter turn of the drawer's outline, bending away from the tab's edge,
/// with the drawer's color on the tab's side of it and the page's on the other.
class _Flare implements ImageStyle {
  const _Flare({required this.above});

  final bool above;

  @override
  String get value {
    final line = _outline.value;
    final fill = AppColors.background.value;
    return 'radial-gradient(circle at 100% ${above ? '0' : '100%'}, transparent 14px, $line 14px, $line 15px, $fill 15px)';
  }
}

/// Two columns of four dots, which tile the grip.
ImageStyle _gripDots(Color color) => _Dots(color);

class _Dots implements ImageStyle {
  const _Dots(this.color);

  final Color color;

  @override
  String get value => 'radial-gradient(circle, ${color.value} 1px, transparent 1.6px)';
}

const ImageStyle _flareAbove = _Flare(above: true);
const ImageStyle _flareBelow = _Flare(above: false);

const Duration _slide = Duration(milliseconds: 260);

/// How long the studio takes to move into its expanded layout, or out of it.
const Duration _morph = Duration(milliseconds: 500);

@css
List<StyleRule> get expandedStyles => [
  // The parts that change places are named, so that a browser which can
  // animate a change of layout moves each from where it was to where it is.
  css('#studio-editor').styles(raw: {'view-transition-name': 'studio-editor'}),
  css('#studio-preview').styles(raw: {'view-transition-name': 'studio-preview'}),
  css('#studio-panels').styles(raw: {'view-transition-name': 'studio-panels'}),
  css('::view-transition-group(*)').styles(
    raw: {'animation-duration': '${_morph.inMilliseconds}ms', 'animation-timing-function': 'ease-in-out'},
  ),
  css.media(MediaQuery.all(minWidth: 901.px), [
    css('html.${StudioClasses.expanded}').styles(
      overflow: Overflow.hidden,
      raw: {'--header-height': '0px'},
    ),
    css('${_expanded('header')}, ${_expanded('footer')}').styles(display: Display.none),
    css(_expanded('#studio-root')).styles(
      display: Display.flex,
      width: Unit.expression('calc(100% - 74px)'),
      height: 100.vh,
      padding: Padding.symmetric(vertical: 8.px),
      boxSizing: BoxSizing.borderBox,
      flexDirection: FlexDirection.column,
    ),
    css(_expanded('#studio-root')).styles(raw: {'height': '100dvh'}),
    // The widths of the editor and the preview are variables, which the
    // divider's script sets as it is dragged.
    css(_expanded('#studio-grid')).styles(
      minHeight: Unit.zero,
      margin: Margin.only(top: 4.px),
      alignItems: AlignItems.stretch,
      gridTemplate: GridTemplate(
        columns: GridTracks([
          GridTrack(TrackSize.minmax(TrackSize(Unit.zero), TrackSize(Unit.variable('--editor-fr')))),
          GridTrack(TrackSize(10.px)),
          GridTrack(TrackSize.minmax(TrackSize(Unit.zero), TrackSize(Unit.variable('--preview-fr')))),
        ]),
        rows: GridTracks([GridTrack(TrackSize.minmax(TrackSize(Unit.zero), TrackSize.fr(1)))]),
        areas: GridAreas(['editor splitter preview']),
      ),
      gap: Gap.all(Unit.zero),
      flex: Flex(grow: 1),
    ),
    // The title makes way.
    css(_expanded('#studio-title')).styles(display: Display.none),
    css(_expanded('#studio-editor')).styles(
      position: Position.static,
      height: Unit.auto,
      minHeight: Unit.zero,
    ),
    css(_expanded('#studio-preview')).styles(
      display: Display.flex,
      minHeight: Unit.zero,
      flexDirection: FlexDirection.column,
    ),
    css(_expanded('#studio-stage')).styles(
      minHeight: Unit.zero,
      aspectRatio: AspectRatio.auto,
      flex: Flex(grow: 1),
    ),
    // The preview fills its room, so it has no handle for its height.
    css(_expanded('#studio-stage-handle')).styles(display: Display.none),
    // The divider between the editor and the preview.
    css(_expanded('#studio-splitter')).styles(
      display: Display.block,
      position: Position.relative(),
      radius: BorderRadius.circular(5.px),
      cursor: Cursor.colResize,
      gridPlacement: GridPlacement.area('splitter'),
      raw: {'touch-action': 'none'},
    ),
    css('${_expanded('#studio-splitter:hover')}, ${_expanded('#studio-splitter:focus-visible')}').styles(
      backgroundColor: AppColors.accent.withOpacity(0.45),
    ),
    // A grip of dots, so that the divider shows itself.
    css(_expanded('#studio-splitter::after')).styles(
      position: Position.absolute(top: Unit.expression('50%'), left: Unit.expression('50%')),
      width: 8.px,
      height: 24.px,
      margin: Margin.only(top: (-12).px, left: (-4).px),
      backgroundImage: _gripDots(AppColors.muted),
      backgroundSize: BackgroundSize.sides(4.px, 6.px),
      raw: {'content': "''"},
    ),
    css('${_expanded('#studio-splitter:hover::after')}, ${_expanded('#studio-splitter:focus-visible::after')}').styles(
      backgroundImage: _gripDots(AppColors.text),
    ),
    // The drawer: out of sight past the left edge until its tab is pressed.
    css(_expanded('#studio-panels')).styles(
      position: Position.fixed(top: 8.px, bottom: 8.px, left: 8.px),
      zIndex: ZIndex(50),
      width: 360.px,
      transition: Transition('transform', duration: _slide, curve: Curve.ease),
      transform: Transform.translate(x: Unit.expression('calc(-100% - 8px)')),
    ),
    css(_expanded('#studio-panels.${StudioClasses.open}')).styles(transform: Transform.none),
    css(_expanded('#studio-panels-body')).styles(
      display: Display.flex,
      height: 100.percent,
      padding: Padding.all(10.px),
      boxSizing: BoxSizing.borderBox,
      border: Border.all(color: _outline, width: 1.px),
      radius: BorderRadius.circular(16.px),
      overflow: Overflow.auto,
      shadow: BoxShadow(offsetX: 8.px, offsetY: Unit.zero, blur: 32.px, color: Color.rgba(0, 0, 0, 0.55)),
      flexDirection: FlexDirection.column,
      alignItems: AlignItems.stretch,
      gap: Gap.all(12.px),
      backgroundColor: AppColors.background,
    ),
    css(_expanded('#studio-panels-body > *')).styles(flex: Flex(shrink: 0)),
    // The tab hangs off the drawer's right edge, so it goes where the drawer
    // goes. It is the drawer's own color and runs over the drawer's outline,
    // and where it meets the drawer its outline flares out, above and below,
    // into the drawer's own, so that the two read as one piece.
    css(_expanded('#studio-panels-tab')).styles(
      display: Display.flex,
      position: Position.absolute(top: Unit.expression('50%'), left: Unit.expression('100%')),
      zIndex: ZIndex(1),
      width: 30.px,
      height: 84.px,
      padding: Padding.zero,
      margin: Margin.only(top: (-42).px, left: (-1).px),
      border: Border.only(
        top: BorderSide(color: _outline, width: 1.px),
        right: BorderSide(color: _outline, width: 1.px),
        bottom: BorderSide(color: _outline, width: 1.px),
        left: BorderSide.none(),
      ),
      radius: BorderRadius.only(
        topLeft: Radius.circular(Unit.zero),
        topRight: Radius.circular(14.px),
        bottomLeft: Radius.circular(Unit.zero),
        bottomRight: Radius.circular(14.px),
      ),
      justifyContent: JustifyContent.center,
      alignItems: AlignItems.center,
      color: AppColors.muted,
      backgroundColor: AppColors.background,
    ),
    css('${_expanded('#studio-panels-tab:hover')}, ${_expanded('#studio-panels-tab:focus-visible')}').styles(
      color: AppColors.text,
    ),
    css('${_expanded('#studio-panels-tab::before')}, ${_expanded('#studio-panels-tab::after')}').styles(
      position: Position.absolute(left: Unit.zero),
      width: 15.px,
      height: 15.px,
      raw: {'content': "''", 'pointer-events': 'none'},
    ),
    css(_expanded('#studio-panels-tab::before')).styles(
      position: Position.absolute(top: (-15).px, left: Unit.zero),
      backgroundImage: _flareAbove,
    ),
    css(_expanded('#studio-panels-tab::after')).styles(
      position: Position.absolute(bottom: (-15).px, left: Unit.zero),
      backgroundImage: _flareBelow,
    ),
  ]),
  // There is nothing to expand where the parts are stacked.
  css.media(MediaQuery.all(maxWidth: 900.px), [
    css('#studio-expand').styles(display: Display.none),
  ]),
];

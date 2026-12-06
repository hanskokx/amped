import 'package:amped_website/common/styles/colors.dart';
import 'package:amped_website/studio/classes.dart';
import 'package:amped_website/studio/styles/studio_colors.dart';
import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';

/// Where the studio's toasts appear, in the bottom right corner of the
/// window. The script puts them here as they come, and takes them away.
///
/// A toast slides up and fades in, waits while a ring around its close button
/// runs down, and slides off to the right. Later toasts stack below earlier
/// ones, overlapping a little.
class ToastStack extends StatelessComponent {
  const ToastStack({super.key});

  static const String id = 'studio-toasts';

  static const Duration _in = Duration(milliseconds: 320);
  static const Duration _out = Duration(milliseconds: 320);

  @override
  Component build(BuildContext context) {
    return div(
      id: id,
      attributes: {'role': 'status', 'aria-live': 'polite', 'aria-relevant': 'additions'},
      [],
    );
  }

  static String _toast([String rest = '']) => '#$id .${StudioClasses.toast}$rest';
  static String _card([String rest = '']) => '#$id .${StudioClasses.toastCard}$rest';

  @css
  static List<StyleRule> get styles => [
    css.keyframes('studio-toast-in', {
      'from': Styles(opacity: 0, transform: Transform.translate(y: 18.px)),
      'to': Styles(opacity: 1, transform: Transform.none),
    }),
    css.keyframes('studio-toast-out', {
      'from': Styles(opacity: 1, transform: Transform.none),
      'to': Styles(opacity: 0, transform: Transform.translate(x: 130.percent)),
    }),
    css.keyframes('studio-toast-ring', {
      'from': Styles(raw: {'stroke-dashoffset': '0'}),
      'to': Styles(raw: {'stroke-dashoffset': '100'}),
    }),
    css('#$id').styles(
      display: Display.flex,
      position: Position.fixed(right: 16.px, bottom: 16.px),
      zIndex: ZIndex(300),
      maxWidth: Unit.expression('calc(100% - 32px)'),
      padding: Padding.only(bottom: 10.px),
      boxSizing: BoxSizing.borderBox,
      overflow: Overflow.hidden,
      pointerEvents: PointerEvents.none,
      flexDirection: FlexDirection.column,
      alignItems: AlignItems.end,
    ),
    css(_toast()).styles(
      margin: Margin.only(bottom: (-10).px),
      pointerEvents: PointerEvents.none,
      animation: Animation(
        name: 'studio-toast-in',
        duration: _in,
        curve: Curve.easeOut,
        fillMode: AnimationFillMode.backwards,
      ),
    ),
    css(_toast('.${StudioClasses.toastLeaving}')).styles(
      animation: Animation(
        name: 'studio-toast-out',
        duration: _out,
        curve: Curve.easeIn,
        fillMode: AnimationFillMode.forwards,
      ),
    ),
    css(_card()).styles(
      display: Display.grid,
      width: 340.px,
      maxWidth: 100.percent,
      padding: Padding.symmetric(vertical: 14.px, horizontal: 16.px),
      boxSizing: BoxSizing.borderBox,
      border: Border.all(color: StudioColors.overlayLine, width: 1.px),
      radius: BorderRadius.circular(14.px),
      shadow: BoxShadow(offsetX: Unit.zero, offsetY: 10.px, blur: 30.px, color: Color.rgba(0, 0, 0, 0.5)),
      cursor: Cursor.grab,
      userSelect: UserSelect.none,
      pointerEvents: PointerEvents.auto,
      alignItems: AlignItems.start,
      gridTemplate: GridTemplate(
        columns: GridTracks([
          GridTrack(TrackSize.auto),
          GridTrack(TrackSize.minmax(TrackSize(Unit.zero), TrackSize.fr(1))),
          GridTrack(TrackSize.auto),
        ]),
      ),
      gap: Gap(column: 12.px),
      backgroundColor: StudioColors.dialog,
      raw: {'touch-action': 'pan-y', 'backdrop-filter': 'blur(12px)'},
    ),
    css('#$id .${StudioClasses.toastIcon}').styles(
      display: Display.flex,
      color: AppColors.accentSoft,
    ),
    css('#$id .${StudioClasses.toastIcon} svg').styles(width: 22.px, height: 22.px),
    css(_card('[data-kind="success"] .${StudioClasses.toastIcon}')).styles(color: StudioColors.good),
    css(_card('[data-kind="warning"] .${StudioClasses.toastIcon}')).styles(color: AppColors.hot),
    css(_card('[data-kind="error"] .${StudioClasses.toastIcon}')).styles(color: StudioColors.bad),
    css('#$id .${StudioClasses.toastText}').styles(
      display: Display.flex,
      minWidth: Unit.zero,
      flexDirection: FlexDirection.column,
      gap: Gap.all(2.px),
      raw: {'overflow-wrap': 'anywhere'},
    ),
    css('#$id .${StudioClasses.toastText} strong').styles(fontSize: 0.95.rem, fontWeight: FontWeight.w700),
    css('#$id .${StudioClasses.toastText} span').styles(
      color: AppColors.muted,
      fontSize: 0.88.rem,
      lineHeight: Unit.expression('1.4'),
    ),
    // The close button: a ring that runs down, and an x in its place while
    // it is pointed at.
    css('#$id .${StudioClasses.toastClose}').styles(
      display: Display.grid,
      position: Position.relative(),
      width: 26.px,
      height: 26.px,
      padding: Spacing.zero,
      margin: Margin.only(top: (-2).px, right: (-4).px),
      border: Border.none,
      radius: BorderRadius.circular(50.percent),
      cursor: Cursor.pointer,
      justifyItems: JustifyItems.center,
      color: AppColors.muted,
      backgroundColor: Colors.transparent,
    ),
    css('#$id .${StudioClasses.toastClose} svg').styles(
      position: Position.absolute(top: Unit.zero, right: Unit.zero, bottom: Unit.zero, left: Unit.zero),
      width: 26.px,
      height: 26.px,
    ),
    css('#$id .${StudioClasses.toastClose} svg[data-when="ring"]').styles(
      transform: Transform.rotate((-90).deg),
      raw: {'fill': 'none'},
    ),
    css('#$id .${StudioClasses.toastTrack}').styles(raw: {'stroke': 'rgba(255,255,255,0.14)', 'stroke-width': '2'}),
    css('#$id .${StudioClasses.toastRing}').styles(
      animation: Animation(
        name: 'studio-toast-ring',
        duration: Duration(seconds: 5),
        curve: Curve.linear,
        fillMode: AnimationFillMode.forwards,
      ),
      raw: {
        'stroke': 'currentColor',
        'stroke-width': '2',
        'stroke-linecap': 'round',
        'stroke-dasharray': '100',
        'animation-duration': 'var(--studio-toast-life, 5s)',
      },
    ),
    css('#$id .${StudioClasses.toastClose} svg[data-when="x"]').styles(
      width: 14.px,
      height: 14.px,
      margin: Margin.all(6.px),
      opacity: 0,
    ),
    // Time stands still while the close button is pointed at, or the toast
    // is held.
    css(
      '#$id .${StudioClasses.toastClose}:hover .${StudioClasses.toastRing}, '
      '#$id .${StudioClasses.toastClose}:focus-visible .${StudioClasses.toastRing}, '
      '#$id .${StudioClasses.toastHeld} .${StudioClasses.toastRing}',
    ).styles(raw: {'animation-play-state': 'paused'}),
    css(
      '#$id .${StudioClasses.toastClose}:hover svg[data-when="ring"], #$id .${StudioClasses.toastClose}:focus-visible svg[data-when="ring"]',
    ).styles(opacity: 0),
    css(
      '#$id .${StudioClasses.toastClose}:hover svg[data-when="x"], #$id .${StudioClasses.toastClose}:focus-visible svg[data-when="x"]',
    ).styles(opacity: 1, color: AppColors.text),
    css('#$id .${StudioClasses.toastClose}:hover, #$id .${StudioClasses.toastClose}:focus-visible').styles(
      backgroundColor: StudioColors.controlHover,
    ),
    css.media(MediaQuery.raw('(prefers-reduced-motion: reduce)'), [
      css(_toast()).styles(animation: Animation.none),
      css(_toast('.${StudioClasses.toastLeaving}')).styles(opacity: 0, animation: Animation.none),
    ]),
  ];
}

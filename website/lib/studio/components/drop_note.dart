import 'package:amped_website/common/styles/colors.dart';
import 'package:amped_website/studio/classes.dart';
import 'package:amped_website/studio/styles/studio_colors.dart';
import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';

/// What covers the window while a file is dragged over it: a target to drop
/// on, which says what may be dropped. The script marks the page when that
/// starts and when it ends.
class DropNote extends StatelessComponent {
  const DropNote({super.key});

  static const String _id = 'studio-drop-note';

  @override
  Component build(BuildContext context) {
    return div(
      id: _id,
      attributes: {'aria-hidden': 'true'},
      [
        div(
          styles: Styles(
            display: Display.flex,
            flexDirection: FlexDirection.column,
            alignItems: AlignItems.center,
            gap: Gap.all(10.px),
          ),
          [
            img(src: '/images/preset-file.png', alt: '', width: 48, height: 48),
            div(
              styles: Styles(fontSize: 1.4.rem, fontWeight: FontWeight.w700),
              [Component.text('Drop to open')],
            ),
            div(
              styles: Styles(color: AppColors.muted, fontSize: 0.95.rem),
              [Component.text('A preset (.ampvis, .avz, .aviz) to edit, or an audio file to play it.')],
            ),
          ],
        ),
      ],
    );
  }

  @css
  static List<StyleRule> get styles => [
    css('#$_id').styles(display: Display.none),
    css('.${StudioClasses.dropping} #$_id').styles(
      display: Display.grid,
      position: Position.fixed(top: 8.px, right: 8.px, bottom: 8.px, left: 8.px),
      zIndex: ZIndex(200),
      border: Border.all(style: BorderStyle.dashed, color: AppColors.accentSoft, width: 3.px),
      radius: BorderRadius.circular(18.px),
      backdropFilter: Filter.blur(10.px),
      pointerEvents: PointerEvents.none,
      alignItems: AlignItems.center,
      justifyItems: JustifyItems.center,
      backgroundColor: StudioColors.dropZone,
    ),
  ];
}

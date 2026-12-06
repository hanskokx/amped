import 'package:amped_website/studio/classes.dart';
import 'package:amped_website/studio/components/studio_icon.dart';
import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';

/// A button of the editor's toolbar: an icon that, pointed at, slides its
/// label out to the right. The button grows over what is beside it, not
/// pushing it, because it sits in a cell of the icon's own size (see the
/// editor's styles).
class ToolbarButton extends StatelessComponent {
  const ToolbarButton(
    this.id,
    this.label, {
    required this.icon,
    this.pressedIcon,
    this.attributes,
    this.atEnd = false,
    super.key,
  });

  final String id;
  final String label;
  final StudioIcon icon;

  /// The icon while the button is switched on, for a toggle.
  final StudioIcon? pressedIcon;

  final Map<String, String>? attributes;

  /// Whether the button stands at the right end of the bar.
  final bool atEnd;

  @override
  Component build(BuildContext context) {
    final pressed = pressedIcon;
    return span(classes: atEnd ? '${StudioClasses.tool} ${StudioClasses.toolEnd}' : StudioClasses.tool, [
      button(
        id: id,
        type: ButtonType.button,
        attributes: attributes,
        [
          RawText(icon.svg(when: pressed == null ? null : 'unpressed')),
          if (pressed != null) RawText(pressed.svg(when: 'pressed')),
          span([Component.text(label)]),
        ],
      ),
    ]);
  }
}

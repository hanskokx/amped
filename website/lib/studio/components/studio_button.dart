import 'package:amped_website/studio/components/studio_icon.dart';
import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';

/// A button of the studio. The page's script finds it by its [id]. How
/// buttons look is `StudioStyles`'.
///
/// A button with an [icon] shows it before the label. A toggle button (one
/// with `aria-pressed`) can have a [pressedIcon] besides: the two take turns
/// as it is pressed. An [iconOnly] button has no visible label, only the
/// one that screen readers read.
class StudioButton extends StatelessComponent {
  const StudioButton(
    this.id,
    this.label, {
    this.icon,
    this.pressedIcon,
    this.iconOnly = false,
    this.attributes,
    this.styles,
    super.key,
  });

  final String id;
  final String label;
  final StudioIcon? icon;
  final StudioIcon? pressedIcon;
  final bool iconOnly;
  final Map<String, String>? attributes;
  final Styles? styles;

  @override
  Component build(BuildContext context) {
    final pressed = pressedIcon;
    return button(
      id: id,
      type: ButtonType.button,
      attributes: {
        if (iconOnly) ...{'aria-label': label, 'title': label},
        ...?attributes,
      },
      styles: styles,
      [
        if (icon != null) RawText(icon!.svg(when: pressed == null ? null : 'unpressed')),
        if (pressed != null) RawText(pressed.svg(when: 'pressed')),
        if (!iconOnly) span([Component.text(label)]),
      ],
    );
  }
}

import 'package:amped_preset/amped_preset.dart';
import 'package:amped_website/studio/classes.dart';
import 'package:amped_website/studio/components/button_row.dart';
import 'package:amped_website/studio/editor/toolbar_button.dart';
import 'package:amped_website/studio/components/studio_icon.dart';
import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';

/// The buttons that act on the document as a whole, at the head of the editor
/// and kept there as the page scrolls.
class EditorActions extends StatelessComponent {
  const EditorActions({required this.presets, super.key});

  /// The presets Amped comes with, as (file, name).
  final List<(String, String)> presets;

  @override
  Component build(BuildContext context) {
    return ButtonRow(
      id: 'studio-actions',
      [
        const ToolbarButton('studio-save', 'Save in this browser', icon: StudioIcon.save),
        const ToolbarButton(
          'studio-undo',
          'Undo',
          icon: StudioIcon.undo,
          attributes: {'disabled': '', 'aria-keyshortcuts': 'Control+Z'},
        ),
        const ToolbarButton(
          'studio-redo',
          'Redo',
          icon: StudioIcon.redo,
          attributes: {'disabled': '', 'aria-keyshortcuts': 'Control+Shift+Z'},
        ),
        const ToolbarButton(
          'studio-format',
          'Format',
          icon: StudioIcon.format,
          attributes: {'aria-keyshortcuts': 'Shift+Alt+F'},
        ),
        div(
          styles: Styles(
            display: Display.flex,
            margin: Margin.only(left: Unit.auto),
            alignItems: AlignItems.center,
          ),
          [
            const ToolbarButton('studio-open', 'Open file…', icon: StudioIcon.open, atEnd: true),
            const ToolbarButton(
              'studio-library',
              'Built-in presets',
              icon: StudioIcon.presets,
              atEnd: true,
              attributes: {'aria-haspopup': 'menu', 'aria-expanded': 'false', 'aria-controls': 'studio-presets-menu'},
            ),
          ],
        ),
        div(
          id: 'studio-presets-menu',
          classes: StudioClasses.menu,
          attributes: {'role': 'menu', 'aria-label': 'Built-in presets', 'hidden': ''},
          [
            for (final (file, name) in presets)
              button(
                type: ButtonType.button,
                attributes: {'role': 'menuitemradio', 'aria-checked': 'false', 'data-file': file},
                [
                  span([Component.text(name)]),
                  RawText(StudioIcon.check.svg(when: 'checked')),
                ],
              ),
          ],
        ),
        input(
          id: 'studio-file',
          type: InputType.file,
          attributes: {'accept': Preset.extensions.map((e) => '.$e').join(','), 'hidden': ''},
        ),
      ],
    );
  }
}

import 'package:amped_website/studio/components/button_row.dart';
import 'package:amped_website/studio/dialogs/studio_dialog.dart';
import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';

/// What the studio asks before opening a file over changes that were never
/// downloaded.
class ReplaceDialog extends StatelessComponent {
  const ReplaceDialog({super.key});

  @override
  Component build(BuildContext context) {
    return StudioDialog(
      id: 'studio-replace',
      title: 'Keep your changes?',
      children: [
        p(
          styles: Styles(raw: {'overflow-wrap': 'anywhere'}),
          [
            span(id: 'studio-replace-name', []),
            Component.text(' has changes you haven’t saved. Opening '),
            span(id: 'studio-replace-next', []),
            Component.text(' replaces them, along with the copy this browser keeps.'),
          ],
        ),
        ButtonRow([
          button(
            attributes: {'value': 'download'},
            [Component.text('Download them, then open')],
          ),
          button(
            attributes: {'value': 'discard'},
            [Component.text('Discard them and open')],
          ),
          button(
            autofocus: true,
            attributes: {'value': 'cancel'},
            [Component.text('Cancel')],
          ),
        ]),
      ],
    );
  }
}

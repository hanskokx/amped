import 'package:amped_website/studio/classes.dart';
import 'package:amped_website/studio/components/banner.dart';
import 'package:amped_website/studio/components/drop_note.dart';
import 'package:amped_website/studio/components/studio_button.dart';
import 'package:amped_website/studio/components/toast_stack.dart';
import 'package:amped_website/studio/data/bundled_presets.dart';
import 'package:amped_website/studio/dialogs/replace_dialog.dart';
import 'package:amped_website/studio/editor/code_editor.dart';
import 'package:amped_website/studio/layout/studio_layout.dart';
import 'package:amped_website/studio/panels/side_panels.dart';
import 'package:amped_website/studio/preview/preview_pane.dart';
import 'package:amped_website/studio/reference/language_reference.dart';
import 'package:amped_website/studio/toolbar/toolbar.dart';
import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';

/// The visualizer studio: a preset's code beside the preset running. This is
/// the page as it is served; `web/studio.dart` brings it to life.
class StudioPage extends StatelessComponent {
  const StudioPage({super.key});

  @override
  Component build(BuildContext context) {
    return Component.fragment([
      Document.head(
        title: 'Amped - Visualizer Studio',
        meta: {
          'description':
              'Write Amped visualizer presets in your browser, and watch them '
              'run as you type.',
        },
        children: [
          script(src: '/studio.dart.js', defer: true),
        ],
      ),
      main_(
        classes: StudioClasses.root,
        id: 'studio-root',
        [
          const Toolbar(),
          Banner(
            id: 'studio-elsewhere',
            hidden: true,
            [
              span([Component.text('This draft changed in another tab, so this one has stopped saving it.')]),
              const StudioButton('studio-keep-mine', 'Keep this tab’s version'),
              const StudioButton('studio-take-theirs', 'Load the other one'),
            ],
          ),
          Banner(
            id: 'studio-no-storage',
            hidden: true,
            [
              span([Component.text('This browser isn’t keeping your work. Download it before you leave.')]),
            ],
          ),
          Component.element(
            tag: 'noscript',
            children: [
              Banner(tag: 'p', [Component.text('The studio needs JavaScript.')]),
            ],
          ),
          StudioLayout([
            CodeEditor(presets: [for (final preset in BundledPresets.all()) (preset.file, preset.name)]),
            const PreviewPane(),
            const SidePanels(),
          ]),
          const ReplaceDialog(),
          const LanguageReference(),
          const DropNote(),
          const ToastStack(),
        ],
      ),
      script(
        id: 'studio-presets',
        attributes: {'type': 'application/json'},
        content: BundledPresets.json(),
      ),
    ]);
  }

  @css
  static List<StyleRule> get styles => [
    css('#studio-root').styles(
      width: Unit.expression('min(1600px, 100% - 32px)'),
      padding: Padding.only(bottom: 48.px),
      margin: Margin.symmetric(horizontal: Unit.auto),
      raw: {'color-scheme': 'dark'},
    ),
  ];
}

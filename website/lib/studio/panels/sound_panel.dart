import 'package:amped_website/common/styles/colors.dart';
import 'package:amped_website/studio/classes.dart';
import 'package:amped_website/studio/components/hint.dart';
import 'package:amped_website/studio/components/panel.dart';
import 'package:amped_website/studio/components/studio_button.dart';
import 'package:amped_website/studio/components/studio_icon.dart';
import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';

/// What the preview reacts to: a demo signal, a file or the microphone, and
/// whether it is heard.
class SoundPanel extends StatelessComponent {
  const SoundPanel({super.key});

  @override
  Component build(BuildContext context) {
    return Panel('Sound', [
      // What the preview is doing with the sound, first.
      Hint(
        '',
        id: 'studio-sound-note',
        attributes: {'role': 'status'},
        styles: Styles(margin: Margin.only(bottom: 12.px)),
      ),
      // One menu for what to listen to: the demo, a file, the microphone, and
      // the means of choosing a file.
      div(
        id: 'studio-source-wrap',
        classes: StudioClasses.dropdown,
        styles: Styles(margin: Margin.only(bottom: 16.px)),
        [
          button(
            id: 'studio-source',
            type: ButtonType.button,
            classes: StudioClasses.dropdownTrigger,
            attributes: {
              'aria-label': 'What the preview reacts to',
              'aria-haspopup': 'menu',
              'aria-expanded': 'false',
              'aria-controls': 'studio-source-menu',
            },
            [
              span(id: 'studio-source-label', [Component.text('Demo signal')]),
              RawText(StudioIcon.chevronDown.svg()),
            ],
          ),
          div(
            id: 'studio-source-menu',
            classes: StudioClasses.menu,
            attributes: {'role': 'menu', 'aria-label': 'What the preview reacts to', 'hidden': ''},
            [
              _item('demo', 'Demo signal', StudioIcon.play, radio: true),
              _item('file', 'Your file', StudioIcon.audioFile, radio: true, hidden: true),
              _item('microphone', 'Microphone', StudioIcon.microphone, radio: true),
              div(attributes: {'role': 'separator'}, []),
              _item('choose', 'Choose audio file…', StudioIcon.open),
            ],
          ),
          input(
            id: 'studio-audio-file',
            type: InputType.file,
            attributes: {'accept': 'audio/*', 'hidden': ''},
          ),
        ],
      ),
      label(
        htmlFor: 'studio-volume',
        styles: Styles(
          display: Display.block,
          margin: Margin.only(bottom: 6.px),
          color: AppColors.muted,
          fontSize: 0.85.rem,
        ),
        [Component.text('Volume')],
      ),
      div(
        styles: Styles(
          display: Display.flex,
          margin: Margin.only(bottom: 14.px),
          alignItems: AlignItems.center,
          gap: Gap.all(12.px),
        ),
        [
          // An icon, which shows whether the sound is off or on. The script
          // keeps its label and `aria-pressed` up to date.
          const StudioButton(
            'studio-sound',
            'Turn sound on',
            icon: StudioIcon.soundOff,
            pressedIcon: StudioIcon.soundOn,
            iconOnly: true,
            attributes: {'aria-pressed': 'false'},
          ),
          input(
            id: _volume,
            type: InputType.range,
            styles: Styles(minWidth: Unit.zero, flex: Flex(grow: 1)),
            attributes: {'min': '0', 'max': '100', 'value': '50'},
          ),
        ],
      ),
      const Hint('Your files and sound stay in your browser. Nothing is uploaded.'),
    ]);
  }

  static const String _volume = 'studio-volume';

  static Component _item(String source, String label, StudioIcon icon, {bool radio = false, bool hidden = false}) {
    return button(
      type: ButtonType.button,
      attributes: {
        'role': radio ? 'menuitemradio' : 'menuitem',
        'data-source': source,
        if (radio) 'aria-checked': source == 'demo' ? 'true' : 'false',
        if (hidden) 'hidden': '',
      },
      [
        RawText(icon.svg()),
        span([Component.text(label)]),
      ],
    );
  }
}

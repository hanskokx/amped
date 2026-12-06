import 'package:amped_website/studio/components/studio_icon.dart';
import 'package:amped_website/studio/panels/settings_panel.dart';
import 'package:amped_website/studio/panels/sound_panel.dart';
import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';

/// The sound and the settings, side by side where there is room. Where the
/// studio fills the page they are a drawer instead, slid in from the left
/// edge by a tab (see the expanded styles).
class SidePanels extends StatelessComponent {
  const SidePanels({super.key});

  static const String _id = 'studio-panels';
  static const String _body = 'studio-panels-body';

  @override
  Component build(BuildContext context) {
    return div(id: _id, [
      div(id: _body, const [SoundPanel(), SettingsPanel()]),
      button(
        id: 'studio-panels-tab',
        type: ButtonType.button,
        attributes: {
          'aria-expanded': 'false',
          'aria-controls': _body,
          'aria-label': 'Show the sound and settings',
          'title': 'Sound and settings',
        },
        [RawText(StudioIcon.sliders.svg())],
      ),
    ]);
  }

  @css
  static List<StyleRule> get styles => [
    css('#$_id').styles(gridPlacement: GridPlacement.area('panels')),
    css('#$_body').styles(
      display: Display.grid,
      alignItems: AlignItems.start,
      gridTemplate: GridTemplate(
        columns: GridTracks([
          GridTrack.repeat(TrackRepeat.autoFit, [GridTrack(TrackSize.minmax(TrackSize(260.px), TrackSize.fr(1)))]),
        ]),
      ),
      gap: Gap.all(12.px),
    ),
    // Only the expanded studio has the tab.
    css('#studio-panels-tab').styles(display: Display.none),
    css.media(MediaQuery.all(maxWidth: 900.px), [
      css('#$_body').styles(
        gridTemplate: GridTemplate(
          columns: GridTracks([GridTrack(TrackSize.minmax(TrackSize(Unit.zero), TrackSize.fr(1)))]),
        ),
      ),
    ]),
  ];
}

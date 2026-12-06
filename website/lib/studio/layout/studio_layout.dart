import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';

/// The editor beside the preview and its panels, or all three stacked on a
/// narrow screen. The three name the areas they take (`editor`, `preview` and
/// `panels`), which is all this has to know of them.
class StudioLayout extends StatelessComponent {
  const StudioLayout(this.children, {super.key});

  final List<Component> children;

  static const String _id = 'studio-grid';

  @override
  Component build(BuildContext context) => div(id: _id, [
    ...children,
    // Dragged to share the width between the editor and the preview, where
    // the studio fills the page.
    div(
      id: 'studio-splitter',
      attributes: {
        'role': 'separator',
        'aria-orientation': 'vertical',
        'aria-label': 'Resize the editor and the preview',
        'aria-valuemin': '25',
        'aria-valuemax': '75',
        'tabindex': '0',
      },
      [],
    ),
  ]);

  @css
  static List<StyleRule> get styles => [
    css('#$_id').styles(
      display: Display.grid,
      margin: Margin.only(top: 8.px),
      alignItems: AlignItems.start,
      gridTemplate: GridTemplate(
        columns: GridTracks([_shrinkable, _shrinkable]),
        rows: GridTracks([GridTrack(TrackSize.auto), GridTrack(TrackSize.fr(1))]),
        areas: GridAreas(['editor preview', 'editor panels']),
      ),
      gap: Gap.all(16.px),
    ),
    css.media(MediaQuery.all(maxWidth: 900.px), [
      css('#$_id').styles(
        gridTemplate: GridTemplate(
          columns: GridTracks([_shrinkable]),
          rows: GridTracks.none,
          areas: GridAreas(['preview', 'editor', 'panels']),
        ),
      ),
    ]),
  ];

  /// A column that may shrink below its content, so that the code scrolls
  /// instead of stretching the page.
  static final GridTrack _shrinkable = GridTrack(TrackSize.minmax(TrackSize(Unit.zero), TrackSize.fr(1)));
}

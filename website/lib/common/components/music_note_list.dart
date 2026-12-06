import 'package:amped_website/common/styles/colors.dart';
import 'package:amped_website/common/styles/reveal.dart';
import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';

class MusicNoteList extends StatelessComponent {
  final List<Component> ticks;

  MusicNoteList(this.ticks, {super.key});

  @override
  Component build(BuildContext context) {
    return ul(
      styles: Styles(
        padding: Spacing.zero,
        listStyle: ListStyle.none,
        color: AppColors.muted,
        textAlign: TextAlign.left,
      ),
      [
        for (final Component tick in ticks)
          div([
            Reveal(
              delayMs: 120 * ticks.indexOf(tick) + 50,
              li(
                classes: "music-note-list-item",
                styles: Styles(
                  position: Position.relative(),
                  padding: Padding.only(left: 1.6.em),
                  margin: Margin.symmetric(vertical: 10.px),
                ),
                [tick],
              ),
            ),
          ]),
      ],
    );
  }

  @css
  static List<StyleRule> get styles => [
    css('.music-note-list-item::before').styles(
      content: '♪',
      position: Position.absolute(left: 0.px),
      color: AppColors.accent,
      fontWeight: FontWeight.bold,
    ),
  ];
}

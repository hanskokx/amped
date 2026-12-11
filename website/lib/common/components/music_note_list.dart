import "package:amped_website/common/styles/colors.dart";
import "package:amped_website/common/styles/reveal.dart";
import "package:jaspr/dom.dart";
import "package:jaspr/jaspr.dart";

class MusicNoteList extends StatelessComponent {
  final List<Component> ticks;

  const MusicNoteList(this.ticks, {super.key});

  @override
  Component build(BuildContext context) {
    return ul(
      styles: const Styles(
        padding: Spacing.zero,
        listStyle: ListStyle.none,
        color: AppColors.muted,
        textAlign: TextAlign.left,
      ),
      [
        for (final (int i, Component tick) in ticks.indexed)
          Reveal(
            tag: "li",
            delayMs: 120 * i + 50,
            classes: "music-note-list-item",
            styles: Styles(
              position: const Position.relative(),
              padding: Padding.only(left: 1.6.em),
              margin: Margin.symmetric(vertical: 10.px),
            ),
            [tick],
          ),
      ],
    );
  }

  @css
  static List<StyleRule> get styles => [
    css(".music-note-list-item::before").styles(
      content: "♪",
      position: Position.absolute(left: 0.px),
      color: AppColors.accent,
      fontWeight: FontWeight.bold,
    ),
  ];
}

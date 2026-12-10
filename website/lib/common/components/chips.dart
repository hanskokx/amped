import "package:amped_website/common/styles/colors.dart";
import "package:jaspr/dom.dart";
import "package:jaspr/jaspr.dart";

/// Something a [Chips] list can show as a chip.
abstract interface class ChipLabel {
  String get label;
}

/// A row of small pills, such as file extensions.
class Chips extends StatelessComponent {
  const Chips(
    this.items, {
    this.justify,
    this.maxWidth,
    this.margin = Spacing.zero,
    super.key,
  });

  final List<ChipLabel> items;
  final JustifyContent? justify;
  final Unit? maxWidth;
  final Spacing margin;

  @override
  Component build(BuildContext context) {
    return ul(
      // `chips` lets a section that centers its text center these too.
      classes: "chips",
      styles: Styles(
        display: Display.flex,
        maxWidth: maxWidth,
        padding: Spacing.zero,
        margin: margin,
        flexWrap: FlexWrap.wrap,
        justifyContent: justify,
        gap: Gap.all(8.px),
        listStyle: ListStyle.none,
      ),
      [
        for (final item in items)
          li(
            styles: Styles(
              padding: Padding.symmetric(vertical: 4.px, horizontal: 14.px),
              border: Border.all(style: BorderStyle.solid, color: AppColors.line, width: 1.px),
              radius: BorderRadius.circular(99.px),
              fontFamily: const FontFamily.list([
                FontFamilies.uiMonospace,
                FontFamily("Menlo"),
                FontFamily("Consolas"),
                FontFamilies.monospace,
              ]),
              fontSize: 0.85.rem,
              backgroundColor: AppColors.card,
            ),
            [Component.text(item.label)],
          ),
      ],
    );
  }
}

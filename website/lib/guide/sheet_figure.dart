import "package:amped_skin_project/amped_skin_project.dart";
import "package:amped_website/common/styles/colors.dart";
import "package:jaspr/dom.dart";
import "package:jaspr/jaspr.dart";

/// A bitmap of a classic skin with its pieces outlined, and a list of where
/// each one is. The picture is the starter skin's, which is Amped's own.
class SheetFigure extends StatelessComponent {
  const SheetFigure(this.sheet, {super.key});

  /// The bitmap's name without the suffix (`cbuttons`).
  final String sheet;

  /// A sprite's id as words: `titlebar.clutter` is "Titlebar · clutter".
  static String _label(String id) {
    final String words = id
        .split(".")
        .map(
          (part) => part
              .replaceAll("_", " ")
              .replaceAllMapped(RegExp("([a-z0-9])([A-Z])"), (m) => "${m[1]} ${m[2]!.toLowerCase()}"),
        )
        .join(" · ");
    return words[0].toUpperCase() + words.substring(1);
  }

  /// The outline of [s], half a pixel in so that it stays on its own piece.
  static String _outline(ClassicSprite s) {
    final String title = "${_label(s.id)}: ${s.w} by ${s.h} at ${s.x}, ${s.y}";
    final String place = 'x="${s.x + 0.5}" y="${s.y + 0.5}" width="${s.w - 1}" height="${s.h - 1}"';
    return "<rect $place><title>$title</title></rect>";
  }

  @override
  Component build(BuildContext context) {
    final ClassicSheet size = classicSheet(sheet)!;
    final List<ClassicSprite> sprites = classicSpritesOf(sheet);
    final String name = "$sheet, ${size.width} by ${size.height} pixels";
    final String outlines = [
      for (final ClassicSprite s in sprites) _outline(s),
    ].join();
    return figure(classes: "sheet", [
      figcaption([Component.text(name)]),
      div(classes: "sheet-picture", styles: Styles(maxWidth: (size.width * 2).px), [
        img(src: "skin_sheets/$sheet.png", alt: "The starter skin's $sheet bitmap"),
        RawText('<svg viewBox="0 0 ${size.width} ${size.height}" aria-hidden="true">$outlines</svg>'),
      ]),
      if (sprites.isNotEmpty)
        details([
          const summary([Component.text("Where each piece is")]),
          table([
            const thead([
              tr([
                th([Component.text("Piece")]),
                th([Component.text("x, y")]),
                th([Component.text("Size")]),
              ]),
            ]),
            tbody([
              for (final ClassicSprite s in sprites)
                tr([
                  td([Component.text(_label(s.id))]),
                  td([Component.text("${s.x}, ${s.y}")]),
                  td([Component.text("${s.w} by ${s.h}")]),
                ]),
            ]),
          ]),
        ]),
    ]);
  }

  @css
  static List<StyleRule> get styles => [
    css(".sheet").styles(
      margin: Margin.symmetric(vertical: 16.px, horizontal: Unit.zero),
    ),
    css(".sheet figcaption, .sheet summary").styles(color: AppColors.muted, fontSize: 0.9.rem),
    css(".sheet summary").styles(
      margin: Margin.only(top: 6.px),
      cursor: Cursor.pointer,
    ),
    css(".sheet-picture").styles(
      position: const Position.relative(),
      margin: Margin.only(top: 6.px),
    ),
    css(".sheet-picture img").styles(
      display: Display.block,
      width: 100.percent,
      raw: {"image-rendering": "pixelated"},
    ),
    css(".sheet-picture svg").styles(
      position: const Position.absolute(top: Unit.zero, left: Unit.zero),
      width: 100.percent,
      height: 100.percent,
    ),
    css(".sheet-picture rect").styles(
      raw: {
        "fill": "transparent",
        "stroke": "rgba(181, 140, 255, 0.7)",
        "stroke-width": "1",
        "vector-effect": "non-scaling-stroke",
      },
    ),
    css(".sheet-picture rect:hover").styles(raw: {"stroke": "#fff", "stroke-width": "2"}),
  ];
}

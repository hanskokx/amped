import "package:amped_skin_project/amped_skin_project.dart";
import "package:amped_website/common/styles/colors.dart";
import "package:jaspr/dom.dart";
import "package:jaspr/jaspr.dart";

/// A bitmap of a classic skin with its pieces outlined, and a list of where
/// each one is. The picture is the starter skin's, which is Amped's own.
///
/// Tapping a piece names it under the picture and marks its row in the list.
/// It is a client component because it answers to taps.
@client
class SheetFigure extends StatefulComponent {
  const SheetFigure(this.sheet, {super.key});

  /// The bitmap's name without the suffix (`cbuttons`).
  final String sheet;

  @override
  State<SheetFigure> createState() => _SheetFigureState();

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
    // A touch screen keeps the hover on the last piece tapped, even after a
    // second tap has let go of it.
    css.media(const MediaQuery.raw("(hover: hover)"), [
      css(".sheet-picture rect:hover").styles(raw: {"stroke": "#fff", "stroke-width": "2"}),
    ]),
    css(".sheet-picture rect").styles(cursor: Cursor.pointer),
    css(".sheet-picture rect.selected").styles(
      raw: {"fill": "rgba(181, 140, 255, 0.25)", "stroke": "#fff", "stroke-width": "2"},
    ),
    css(".sheet-picked").styles(
      margin: Margin.only(top: 6.px, bottom: Unit.zero),
      fontSize: 0.9.rem,
    ),
    css(".sheet tbody tr").styles(cursor: Cursor.pointer),
    css(".sheet tr.selected").styles(raw: {"background": "rgba(181, 140, 255, 0.2)"}),
    css(".sheet tr.selected td").styles(color: AppColors.text),
  ];
}

class _SheetFigureState extends State<SheetFigure> {
  /// The picked piece, by its id.
  String? _picked;

  /// The list opens at the first pick, so that the marked row can be seen.
  bool _listOpen = false;

  void _pick(String id) {
    setState(() {
      _picked = _picked == id ? null : id;
      _listOpen = true;
    });
  }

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

  static String _describe(ClassicSprite s) => "${_label(s.id)}: ${s.w} by ${s.h} at ${s.x}, ${s.y}";

  /// The outline of [s], half a pixel in so that it stays on its own piece.
  Component _outline(ClassicSprite s) {
    return rect(
      classes: s.id == _picked ? "selected" : null,
      x: "${s.x + 0.5}",
      y: "${s.y + 0.5}",
      width: "${s.w - 1}",
      height: "${s.h - 1}",
      events: {"click": (_) => _pick(s.id)},
      [
        Component.element(tag: "title", children: [Component.text(_describe(s))]),
      ],
    );
  }

  @override
  Component build(BuildContext context) {
    final String sheet = component.sheet;
    final ClassicSheet size = classicSheet(sheet)!;
    final List<ClassicSprite> sprites = classicSpritesOf(sheet);
    final ClassicSprite? picked = sprites.where((s) => s.id == _picked).firstOrNull;
    final String name = "$sheet, ${size.width} by ${size.height} pixels";
    // The smallest are drawn last, on top: where pieces overlap, it is the one
    // meant.
    final List<ClassicSprite> drawn = [...sprites]..sort((a, b) => (b.w * b.h).compareTo(a.w * a.h));
    return figure(classes: "sheet", [
      figcaption([Component.text(name)]),
      div(classes: "sheet-picture", styles: Styles(maxWidth: (size.width * 2).px), [
        img(src: "skin_sheets/$sheet.png", alt: "The starter skin's $sheet bitmap"),
        svg(
          viewBox: "0 0 ${size.width} ${size.height}",
          attributes: const {"aria-hidden": "true"},
          [for (final ClassicSprite s in drawn) _outline(s)],
        ),
      ]),
      if (sprites.isNotEmpty) ...[
        p(
          classes: "sheet-picked",
          attributes: const {"aria-live": "polite"},
          [Component.text(picked == null ? "Tap a piece to see its name." : _describe(picked))],
        ),
        details(open: _listOpen, [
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
                tr(
                  classes: s.id == _picked ? "selected" : null,
                  events: {"click": (_) => _pick(s.id)},
                  [
                    td([Component.text(_label(s.id))]),
                    td([Component.text("${s.x}, ${s.y}")]),
                    td([Component.text("${s.w} by ${s.h}")]),
                  ],
                ),
            ]),
          ]),
        ]),
      ],
    ]);
  }
}

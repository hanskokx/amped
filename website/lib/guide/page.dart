import "package:amped_website/common/links.dart";
import "package:amped_website/common/styles/colors.dart";
import "package:amped_website/common/styles/wrap.dart";
import "package:jaspr/dom.dart";
import "package:jaspr/jaspr.dart";

import "classes.dart";
import "highlight.dart";
import "markdown.dart";
import "reference.dart";
import "sheet_figure.dart";

/// How to make a skin with the skin studio: getting started, or with a [kind]
/// the studio's reference for that kind of skin.
class SkinGuidePage extends StatelessComponent {
  const SkinGuidePage({this.kind, super.key});

  final SkinKind? kind;

  static const String _start = """
Amped's **Skin Studio** is where skins are made. It is part of Amped on macOS,
Windows and Linux: open it from **Skins > Skin Studio...** or
**Window > Studio**.

1. **Start a skin.** A new **classic** skin comes with every bitmap the player
   draws already painted, so you can change one piece at a time. A new
   **modern** skin starts as a copy of Amped Modern, with its scripts.
2. **Or open one.** The studio opens `.wsz`, `.wal` and `.zip` skins, folders
   and its own `.ampskin` projects. You can also drop them on its window.
3. **Draw and write.** Pictures open in the image editor, which has layers,
   masks and layer styles. XML and Maki scripts open in the code editor.
4. **Watch it.** The preview shows the skin as the player draws it.
5. **Export as skin.** Saving keeps your project. Only **Export as skin** makes
   the file Amped can wear: a `.wsz` for a classic skin, a `.wal` for a modern
   one. It packs what the skin uses, plus its readme and license.

The studio has this guide too, under its reference.
""";

  @override
  Component build(BuildContext context) {
    final SkinKind? kind = this.kind;
    final String title = kind == null ? "How to make a skin" : kind.title;
    final Map<String, String> guides = {
      for (final SkinKind each in SkinKind.values)
        for (final String id in each.guides) id: SkinReference.guide(id),
    };
    return Component.fragment([
      Document.head(title: "Amped - $title"),
      article(
        classes: "skin-guide",
        styles: Wrap.styles.combine(
          Styles(
            maxWidth: 800.px,
            padding: Padding.only(top: 40.px, bottom: 72.px),
          ),
        ),
        [
          h1([Component.text(title)]),
          if (kind == null) ...[
            RawText(guideHtml(_start, page: Links.skinGuide)),
            nav([
              for (final SkinKind each in SkinKind.values) ...[
                h2([
                  a(href: each.path, [Component.text(each.title)]),
                ]),
                _contents(guides, each),
              ],
            ]),
          ] else ...[
            p([
              const a(href: Links.skinGuide, [Component.text("Getting started")]),
              for (final SkinKind other in SkinKind.values)
                if (other != kind) ...[
                  const Component.text(" · "),
                  a(href: other.path, [Component.text(other.title)]),
                ],
            ]),
            nav([_contents(guides, kind)]),
            for (final String id in kind.guides)
              section(id: id, [
                for (final part in guideParts(guides[id]!))
                  if (part.sheet case final String sheet)
                    SheetFigure(sheet)
                  else
                    RawText(guideHtml(part.markdown!, page: kind.path)),
              ]),
            if (kind == SkinKind.modern)
              const section(id: "maki-classes", [
                h2([Component.text("Maki classes")]),
                p([Component.text("Everything a script can use. Pick a class to see its events and functions.")]),
                MakiClassReference(),
              ]),
          ],
        ],
      ),
    ]);
  }

  /// Links to the guides of [kind], by their first headings.
  Component _contents(Map<String, String> guides, SkinKind kind) {
    return ul([
      for (final (String id, String title) in [
        for (final String id in kind.guides) (id, guides[id]!.split("\n").first.replaceFirst("# ", "").trim()),
        if (kind == SkinKind.modern) ("maki-classes", "Maki classes"),
      ])
        li([
          // The page's address is named, for a bare "#id" would be read from
          // the site's root.
          a(href: "${kind.path}#$id", [Component.text(title)]),
        ]),
    ]);
  }

  @css
  static List<StyleRule> get styles => [
    css(".skin-guide h1").styles(
      margin: Margin.zero,
      fontSize: const Unit.expression("clamp(2.2rem, 6vw, 3.2rem)"),
      lineHeight: const Unit.expression("1.1"),
    ),
    css(".skin-guide h2").styles(
      margin: Margin.only(top: 56.px),
      fontSize: 1.6.rem,
    ),
    css(".skin-guide nav h2").styles(
      margin: Margin.only(top: 24.px, bottom: Unit.zero),
      fontSize: 1.1.rem,
    ),
    css(".skin-guide h3").styles(
      margin: Margin.only(top: 32.px),
      fontSize: 1.2.rem,
    ),
    css(".skin-guide p, .skin-guide li, .skin-guide td").styles(color: AppColors.muted),
    css(".skin-guide strong").styles(color: AppColors.text),
    // A long signature or file name breaks instead of widening a phone.
    css(".skin-guide li").styles(raw: {"overflow-wrap": "anywhere"}),
    css(".skin-guide a").styles(color: AppColors.accentSoft),
    css(".skin-guide code").styles(color: AppColors.text, fontSize: 0.9.em),
    css(".skin-guide pre").styles(
      padding: Padding.all(16.px),
      border: Border.all(style: BorderStyle.solid, color: AppColors.line, width: 1.px),
      radius: BorderRadius.circular(10.px),
      overflow: const Overflow.only(x: Overflow.auto),
      backgroundColor: AppColors.card,
    ),
    // A wide table scrolls by itself instead of widening the page.
    css(".skin-guide table").styles(
      display: Display.block,
      maxWidth: 100.percent,
      overflow: const Overflow.only(x: Overflow.auto),
      raw: {"border-collapse": "collapse"},
    ),
    css(".skin-guide th, .skin-guide td").styles(
      padding: Padding.symmetric(vertical: 6.px, horizontal: 10.px),
      border: Border.only(
        bottom: BorderSide.solid(color: AppColors.line, width: 1.px),
      ),
      textAlign: TextAlign.left,
      raw: {"vertical-align": "top"},
    ),
    css(".maki-class").styles(
      padding: Padding.symmetric(vertical: 8.px),
      border: Border.only(
        bottom: BorderSide.solid(color: AppColors.line, width: 1.px),
      ),
    ),
    css(".maki-class summary").styles(cursor: Cursor.pointer, fontWeight: FontWeight.w700),
    ...highlightStyles,
  ];
}

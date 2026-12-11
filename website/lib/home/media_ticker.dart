import "package:amped_website/common/media_sources.dart";
import "package:amped_website/common/styles/colors.dart";
import "package:jaspr/dom.dart";
import "package:jaspr/jaspr.dart";

class MediaTicker extends StatelessComponent {
  const MediaTicker({this.animate = true, super.key});

  final bool animate;

  @override
  Component build(BuildContext context) {
    return div(
      classes: animate ? "ticker animate" : "ticker",
      styles: Styles(
        padding: Padding.symmetric(vertical: 16.px),
        border: Border.symmetric(
          vertical: BorderSide.solid(color: AppColors.line, width: 1.px),
        ),
        overflow: Overflow.hidden,
        raw: {
          "mask-image": "linear-gradient(90deg, transparent, #000 12%, #000 88%, transparent)",
        },
      ),
      [
        ul(
          styles: const Styles(
            display: Display.flex,
            padding: Spacing.zero,
            margin: Spacing.zero,
            listStyle: ListStyle.none,
            color: AppColors.muted,
            fontWeight: FontWeight.w700,
            whiteSpace: WhiteSpace.noWrap,
          ),
          [
            for (final s in MediaSources.values) li([Component.text(s.label)]),
            // Seen only by the scrolling ticker, which needs it to loop.
            if (animate)
              for (final s in MediaSources.values)
                li(
                  classes: "copy",
                  attributes: const {"aria-hidden": "true"},
                  [Component.text(s.label)],
                ),
          ],
        ),
      ],
    );
  }

  @css
  static List<StyleRule> get styles => [
    const StyleRule.keyframes(
      name: "scroll",
      styles: {
        "from": Styles(raw: {"transform": "translateX(0)"}),
        "to": Styles(raw: {"transform": "translateX(-50%)"}),
      },
    ),

    css(".ticker li::before").styles(
      content: "♪ ",
      color: AppColors.accent,
    ),

    // Static layout (wrapped, centered).
    css(".ticker ul").styles(
      flexWrap: FlexWrap.wrap,
      justifyContent: JustifyContent.center,
      gap: Gap(row: 8.px, column: 40.px),
    ),

    // Scrolling layout.
    css(".ticker.animate ul").styles(
      width: Unit.maxContent,
      flexWrap: FlexWrap.nowrap,
      justifyContent: JustifyContent.start,
      gap: const Gap.all(Unit.zero),
      raw: {
        "animation": "scroll 34s linear infinite",
      },
    ),

    css(".ticker.animate li").styles(
      padding: Padding.only(right: 40.px),
    ),

    css(".ticker.animate:hover ul").styles(
      raw: {"animation-play-state": "paused"},
    ),
  ];
}

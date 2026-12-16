import "package:amped_website/common/styles/colors.dart";
import "package:jaspr/dom.dart";
import "package:jaspr/jaspr.dart";

/// The visualizer studio: a preset's code beside the preset running. This is
/// the page as it is served. The studio itself is a Flutter app, shared with
/// Amped's own window of it (`packages/feature/amped_vis_studio`), which
/// `tool/build_studio.sh` builds into `web/studio_app/`; its script puts it
/// in the host element below.
class StudioPage extends StatelessComponent {
  const StudioPage({super.key});

  /// The class the page's root wears while the studio fills the window.
  static const String expanded = "studio-expanded";

  static const String _host = "studio-host";

  @override
  Component build(BuildContext context) {
    return Component.fragment([
      const Document.head(
        title: "Amped - Visualizer Studio",
        meta: {
          "description":
              "Write Amped visualizer presets in your browser, and watch them "
              "run as you type.",
        },
        children: [
          script(src: "/studio_app/studio_boot.js", defer: true),
        ],
      ),
      main_(
        id: "studio-root",
        [
          div(id: "studio-title", [
            h1(
              styles: Styles(
                margin: Margin.zero,
                fontSize: 1.6.rem,
                letterSpacing: (-0.02).em,
                lineHeight: const Unit.expression("1.2"),
              ),
              const [Component.text("Visualizer Studio")],
            ),
          ]),
          div(
            id: _host,
            [
              Component.element(
                tag: "noscript",
                children: [
                  p(
                    styles: Styles(
                      padding: Padding.symmetric(vertical: 10.px, horizontal: 14.px),
                      margin: Margin.symmetric(vertical: 8.px),
                      border: Border.all(color: AppColors.hot, width: 1.px),
                      radius: BorderRadius.circular(10.px),
                    ),
                    const [Component.text("The studio needs JavaScript.")],
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    ]);
  }

  @css
  static List<StyleRule> get styles => [
    css("#studio-root").styles(
      width: const Unit.expression("min(1600px, 100% - 32px)"),
      padding: Padding.only(bottom: 48.px),
      margin: const Margin.symmetric(horizontal: Unit.auto),
      raw: {"color-scheme": "dark"},
    ),
    // The studio's view is as tall as the studio is. Until it is there, the
    // page holds the room it will take.
    css("#$_host").styles(
      position: const Position.relative(),
      minHeight: 640.px,
      overflow: Overflow.hidden,
    ),
    // The studio fills the window: the site's header, title and footer make
    // way, and the view is the window's size.
    css.media(MediaQuery.all(minWidth: 901.px), [
      css("html.$expanded").styles(overflow: Overflow.hidden),
      css("html.$expanded header, html.$expanded footer, html.$expanded #studio-title").styles(display: Display.none),
      css("html.$expanded #$_host").styles(
        position: const Position.fixed(top: Unit.zero, left: Unit.zero, right: Unit.zero, bottom: Unit.zero),
        zIndex: const ZIndex(100),
        width: 100.percent,
        minHeight: Unit.zero,
        backgroundColor: AppColors.background,
        raw: {"height": "100dvh !important"},
      ),
    ]),
  ];
}

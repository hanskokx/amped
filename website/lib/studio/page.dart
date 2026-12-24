import "package:amped_website/common/styles/colors.dart";
import "package:amped_website/common/styles/linear_gradient.dart";
import "package:amped_website/common/styles/motion.dart";
import "package:jaspr/dom.dart";
import "package:jaspr/jaspr.dart";

/// The visualizer studio: a preset's code beside the preset running. This is
/// the page as it is served. The studio itself is a Flutter app, shared with
/// Amped's own window of it (`packages/feature/amped_vis_studio`), which
/// `tool/build_studio.sh` builds into `web/studio_app/`; its script puts it
/// in the host element below, and takes the loader above it away once the studio
/// shows.
class StudioPage extends StatelessComponent {
  const StudioPage({super.key});

  /// The class the page's root wears while the studio fills the window.
  static const String expanded = "studio-expanded";

  static const String _stage = "studio-stage";
  static const String _host = "studio-host";
  static const String _loader = "studio-loader";
  static const String _keyframes = "studio-loader-eq";

  /// How far each of the five bars is through its bounce when the page loads,
  /// so they don't move in step.
  static const List<int> _delays = [-200, -500, -800, -350, -650];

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
          div(id: _stage, [
            // Shown from the first paint, before any script has loaded, over
            // the host: Flutter empties the host as it starts. The studio's
            // script removes it once the studio shows.
            div(
              id: _loader,
              attributes: const {"role": "status"},
              styles: Styles(
                display: Display.flex,
                position: const Position.absolute(
                  top: Unit.zero,
                  left: Unit.zero,
                  right: Unit.zero,
                  bottom: Unit.zero,
                ),
                zIndex: const ZIndex(1),
                border: Border.all(color: AppColors.line, width: 1.px),
                radius: BorderRadius.circular(12.px),
                flexDirection: FlexDirection.column,
                justifyContent: JustifyContent.center,
                alignItems: AlignItems.center,
                gap: Gap.all(20.px),
                backgroundColor: AppColors.card,
              ),
              [
                div(
                  classes: "studio-loader-bars",
                  attributes: const {"aria-hidden": "true"},
                  styles: Styles(
                    display: Display.flex,
                    height: 64.px,
                    alignItems: AlignItems.end,
                    gap: Gap.all(8.px),
                  ),
                  [
                    for (final _ in _delays)
                      span(
                        styles: Styles(
                          width: 12.px,
                          height: 100.percent,
                          radius: BorderRadius.circular(3.px),
                          backgroundImage: LinearGradientStyle(
                            angle: 180.deg,
                            stops: [AppColors.hot, AppColors.accent],
                          ),
                          // The gradient is drawn once across the track's 64px, so
                          // it stays in place while the bar rises and falls.
                          raw: {
                            "background-size": "12px 64px",
                            "background-position": "bottom",
                            "background-repeat": "no-repeat",
                          },
                        ),
                        const [],
                      ),
                  ],
                ),
                p(
                  styles: Styles(
                    margin: Margin.zero,
                    color: AppColors.muted,
                    fontSize: 16.px,
                  ),
                  const [Component.text("Loading the studio")],
                ),
                div(
                  styles: Styles(
                    width: 200.px,
                    height: 4.px,
                    radius: BorderRadius.circular(2.px),
                    overflow: Overflow.hidden,
                    backgroundColor: AppColors.line,
                  ),
                  [
                    // Its width is set by the studio's script as the files arrive.
                    div(
                      classes: "studio-loader-fill",
                      styles: Styles(
                        width: Unit.zero,
                        height: 100.percent,
                        radius: BorderRadius.circular(2.px),
                        backgroundColor: AppColors.accent,
                        raw: {"transition": "width 0.2s linear"},
                      ),
                      const [],
                    ),
                  ],
                ),
              ],
            ),
            div(
              id: _host,
              [
                Component.element(
                  tag: "noscript",
                  children: [
                    // With no script, nothing will ever remove the loader.
                    const Component.element(
                      tag: "style",
                      children: [Component.text("#$_loader{display:none}")],
                    ),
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
          ]),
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
    // The loader covers this, which is as big as the host it holds.
    css("#$_stage").styles(position: const Position.relative()),
    // The studio's view is as tall as the studio is. Until it is there, the
    // page holds the room it will take.
    css("#$_host").styles(
      position: const Position.relative(),
      minHeight: 640.px,
      overflow: Overflow.hidden,
    ),
    // Each bar is always the track's full height, and the animation clips it
    // down to the part that shows, so the gradient never moves with the bar.
    css.keyframes(_keyframes, {
      "0%": const Styles(raw: {"clip-path": "inset(81% 0 0 0)"}),
      "50%": const Styles(raw: {"clip-path": "inset(0% 0 0 0)"}),
      "100%": const Styles(raw: {"clip-path": "inset(81% 0 0 0)"}),
    }),
    for (final (n, delay) in _delays.indexed)
      css("#$_loader .studio-loader-bars span:nth-child(${n + 1})").styles(
        animation: Animation(
          name: _keyframes,
          duration: const Duration(milliseconds: 1100),
          curve: Curve.easeInOut,
          delay: Duration(milliseconds: delay),
        ),
        raw: Motion.infinite,
      ),
    // Under reduced motion the bars stand still at about half height.
    css.media(const MediaQuery.raw("(prefers-reduced-motion: reduce)"), [
      css("#$_loader .studio-loader-bars span").styles(
        animation: Animation.none,
        raw: {"clip-path": "inset(50% 0 0 0)"},
      ),
    ]),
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

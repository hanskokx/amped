import "package:amped_website/common/styles/colors.dart";
import "package:amped_website/common/styles/linear_gradient.dart";
import "package:jaspr/dom.dart";
import "package:jaspr/jaspr.dart";
import "package:universal_web/js_interop.dart";
import "package:universal_web/web.dart" as web;

/// The header's bottom outline. Like the media ticker's, it fades out toward
/// the sides, and it fades in only once the page has scrolled under the
/// header, or while the menu is open.
@client
class HeaderEdge extends StatefulComponent {
  const HeaderEdge({super.key});

  @override
  State<HeaderEdge> createState() => _HeaderEdgeState();

  @css
  static List<StyleRule> get styles => [
    css(".header-edge").styles(
      position: Position.absolute(left: Unit.zero, right: Unit.zero, bottom: (-1).px),
      height: 1.px,
      opacity: 0,
      pointerEvents: PointerEvents.none,
      transition: const Transition("opacity", duration: Duration(milliseconds: 300), curve: Curve.ease),
      backgroundImage: LinearGradientStyle(
        angle: 90.deg,
        stops: [Colors.transparent, AppColors.line, AppColors.line, Colors.transparent],
        positions: [Unit.zero, 12.percent, 88.percent, 100.percent],
      ),
    ),
    // Shown once the page has scrolled, and always while the menu is open.
    css(".header-edge.visible, .site-header:has(.site-nav-panel.open) .header-edge").styles(opacity: 1),
  ];
}

class _HeaderEdgeState extends State<HeaderEdge> {
  bool _scrolled = false;
  JSFunction? _onScroll;

  @override
  void initState() {
    super.initState();
    if (kIsWeb) {
      _onScroll = ((web.Event _) => _update()).toJS;
      web.window.addEventListener("scroll", _onScroll, web.AddEventListenerOptions(passive: true));
      // The page may open already scrolled, such as after a reload.
      context.binding.addPostFrameCallback(_update);
    }
  }

  void _update() {
    final scrolled = web.window.scrollY > 0;
    if (scrolled != _scrolled) setState(() => _scrolled = scrolled);
  }

  @override
  void dispose() {
    if (_onScroll case final listener?) web.window.removeEventListener("scroll", listener);
    super.dispose();
  }

  @override
  Component build(BuildContext context) {
    return div(
      classes: _scrolled ? "header-edge visible" : "header-edge",
      attributes: const {"aria-hidden": "true"},
      const [],
    );
  }
}

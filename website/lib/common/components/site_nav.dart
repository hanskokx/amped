import "package:amped_website/common/links.dart";
import "package:amped_website/common/styles/colors.dart";
import "package:amped_website/common/styles/linear_gradient.dart";
import "package:amped_website/common/styles/wrap.dart";
import "package:jaspr/dom.dart";
import "package:jaspr/jaspr.dart";
import "package:universal_web/js_interop.dart";
import "package:universal_web/web.dart" as web;

/// The header's links. The link for the page or section you're on stands out:
/// on the landing page it follows you as you scroll from section to section.
///
/// On narrow screens the links fold into a pill: a little equalizer, with the
/// name of the section you're in beside it. It opens a sheet of links under
/// the header, and its bars play while the sheet is open.
@client
class SiteNav extends StatefulComponent {
  const SiteNav({required this.home, required this.studio, required this.studioPath, super.key});

  /// Whether this is the landing page, whose sections the links lead to.
  final bool home;

  /// Whether this is the visualizer studio.
  final bool studio;

  /// Where the visualizer studio is served.
  final String studioPath;

  /// Below this width the links fold into the menu.
  static const int narrowWidth = 720;

  @override
  State<SiteNav> createState() => _SiteNavState();

  static const Duration _fade = Duration(milliseconds: 300);

  @css
  static List<StyleRule> get styles => [
    css(".site-nav-links").styles(
      display: Display.flex,
      gap: Gap.all(24.px),
    ),
    css(".site-nav a").styles(
      transition: const Transition("color", duration: _fade, curve: Curve.ease),
      color: AppColors.muted,
      textDecoration: TextDecoration.none,
    ),
    css(".site-nav a:hover, .site-nav a.current").styles(color: AppColors.text),
    css('.site-nav a[aria-current="page"]').styles(
      color: AppColors.text,
      fontWeight: FontWeight.bold,
    ),

    // The pill that opens the menu, hidden until the screen is narrow.
    css(".site-nav-toggle").styles(
      display: Display.none,
      height: 36.px,
      padding: Padding.symmetric(vertical: Unit.zero, horizontal: 12.px),
      border: Border.all(style: BorderStyle.solid, color: AppColors.line, width: 1.px),
      radius: BorderRadius.circular(999.px),
      cursor: Cursor.pointer,
      transition: const Transition("border-color", duration: _fade, curve: Curve.ease),
      alignItems: AlignItems.center,
      gap: Gap.all(10.px),
      color: AppColors.text,
      fontFamily: FontFamily.inherit,
      fontSize: 0.95.rem,
      fontWeight: FontWeight.w600,
      backgroundColor: AppColors.card,
    ),
    css('.site-nav-toggle:hover, .site-nav-toggle[aria-expanded="true"]').styles(
      border: Border.all(style: BorderStyle.solid, color: AppColors.accentSoftest, width: 1.px),
    ),
    // A little equalizer, like the ones on the feature cards. Its bars
    // play while the menu is open, or while the pill is hovered.
    StyleRule.keyframes(
      name: "site-nav-eq",
      styles: {
        "from": Styles(height: 25.percent),
        "to": Styles(height: 100.percent),
      },
    ),
    css(".site-nav-toggle .eq").styles(
      display: Display.flex,
      height: 16.px,
      alignItems: AlignItems.end,
      gap: Gap.all(2.px),
    ),
    css(".site-nav-toggle .eq i").styles(
      width: 3.px,
      height: 45.percent,
      radius: BorderRadius.circular(2.px),
      transition: const Transition("height", duration: _fade, curve: Curve.ease),
      backgroundImage: const LinearGradientStyle(stops: [AppColors.hot, AppColors.accent]),
    ),
    css(".site-nav-toggle .eq i:nth-child(2)").styles(height: 90.percent),
    css(".site-nav-toggle .eq i:nth-child(3)").styles(height: 65.percent),
    css(".site-nav-toggle .eq i:nth-child(4)").styles(height: 30.percent),
    for (final (n, delay) in [(1, 0), (2, -500), (3, -250), (4, -600)])
      css(
        ".site-nav-toggle:hover .eq i:nth-child($n), "
        '.site-nav-toggle[aria-expanded="true"] .eq i:nth-child($n)',
      ).styles(
        animation: Animation(
          name: "site-nav-eq",
          duration: const Duration(milliseconds: 700),
          curve: Curve.easeInOut,
          delay: Duration(milliseconds: delay),
          direction: AnimationDirection.alternate,
        ),
        // Jaspr writes an endless count as "infinity", which CSS doesn't
        // accept.
        raw: {"animation-iteration-count": "infinite"},
      ),
    css("@media (prefers-reduced-motion: reduce)", [
      css(".site-nav-toggle .eq i").styles(animation: Animation.none),
    ]),

    // The sheet of links under the header.
    css(".site-nav-panel").styles(
      display: Display.none,
      position: Position.absolute(top: 100.percent, left: Unit.zero, right: Unit.zero),
      padding: Padding.only(top: 8.px, bottom: 16.px),
      border: Border.only(
        bottom: BorderSide.solid(color: AppColors.line, width: 1.px),
      ),
      opacity: 0,
      visibility: Visibility.hidden,
      shadow: BoxShadow(offsetX: Unit.zero, offsetY: 24.px, blur: 48.px, color: const Color.rgba(0, 0, 0, 0.5)),
      pointerEvents: PointerEvents.none,
      transition: const Transition.combine([
        Transition("opacity", duration: _fade, curve: Curve.ease),
        Transition("transform", duration: _fade, curve: Curve.ease),
        Transition("visibility", duration: _fade),
      ]),
      transform: Transform.translate(y: (-8).px),
      // Solid, so the page never shows through the links.
      backgroundColor: AppColors.background,
    ),
    // While the sheet is open, the bar above it turns just as solid, so the
    // two read as one.
    css(".site-header:has(.site-nav-panel.open)").styles(
      backgroundColor: AppColors.background,
    ),
    css(".site-nav-panel.open").styles(
      opacity: 1,
      visibility: Visibility.visible,
      pointerEvents: PointerEvents.auto,
      transform: Transform.none,
    ),
    css(".site-nav-panel a").styles(
      display: Display.block,
      padding: Padding.symmetric(vertical: 14.px),
      opacity: 0,
      transform: Transform.translate(y: (-4).px),
      color: AppColors.text,
      fontSize: 1.1.rem,
      fontWeight: FontWeight.w600,
    ),
    css('.site-nav-panel a.current, .site-nav-panel a[aria-current="page"]').styles(
      color: AppColors.accentSoft,
    ),
    // The links to a section on the landing page say so, the way an anchor is
    // written.
    css('.site-nav-panel a[href*="#"]::before').styles(
      content: "# ",
      color: AppColors.muted,
    ),
    css(".site-nav-panel.open a").styles(
      opacity: 1,
      transform: Transform.none,
    ),

    css.media(MediaQuery.screen(maxWidth: narrowWidth.px), [
      css(".site-nav-links").styles(display: Display.none),
      css(".site-nav-toggle").styles(display: Display.flex),
      css(".site-nav-panel").styles(display: Display.block),
    ]),
  ];
}

class _SiteNavState extends State<SiteNav> {
  /// The landing page's sections the links lead to, by id.
  static const List<(String, String)> _sections = [
    ("mobile", "Mobile"),
    ("skins", "Skins"),
    ("features", "Features"),
    ("visualizers", "Visualizers"),
  ];

  /// The section on screen, which the header marks as where you are.
  String? _current;
  bool _open = false;

  JSFunction? _onScroll;
  JSFunction? _onKey;

  @override
  void initState() {
    super.initState();
    if (!kIsWeb) return;
    _onKey = ((web.KeyboardEvent e) {
      if (e.key == "Escape" && _open) setState(() => _open = false);
    }).toJS;
    web.window.addEventListener("keydown", _onKey);
    if (component.home) {
      _onScroll = ((web.Event _) => _spy()).toJS;
      web.window.addEventListener("scroll", _onScroll, web.AddEventListenerOptions(passive: true));
      context.binding.addPostFrameCallback(_spy);
    }
  }

  /// Finds the section that crosses a line a third of the way down the window.
  void _spy() {
    final line = web.window.innerHeight / 3;
    String? current;
    for (final (id, _) in _sections) {
      final section = web.document.getElementById(id);
      if (section == null) continue;
      final box = section.getBoundingClientRect();
      if (box.top <= line && box.bottom > line) current = id;
    }
    if (current != _current) setState(() => _current = current);
  }

  @override
  void dispose() {
    if (_onScroll case final listener?) web.window.removeEventListener("scroll", listener);
    if (_onKey case final listener?) web.window.removeEventListener("keydown", listener);
    super.dispose();
  }

  void _close(web.Event _) {
    if (_open) setState(() => _open = false);
  }

  /// The links, in order. [menu] staggers them as the menu opens.
  List<Component> _links({bool menu = false}) {
    final base = component.home ? "" : "/";
    int index = 0;
    Component link(String label, String href, {String? section, bool page = false, bool external = false}) {
      final delay = Duration(milliseconds: 40 * index++);
      return a(
        href: href,
        target: external ? Target.blank : null,
        classes: section != null && section == _current ? "current" : null,
        attributes: {if (page) "aria-current": "page"},
        styles: menu
            ? Styles(
                transition: Transition.combine([
                  Transition("opacity", duration: SiteNav._fade, delay: delay, curve: Curve.ease),
                  Transition("transform", duration: SiteNav._fade, delay: delay, curve: Curve.ease),
                  const Transition("color", duration: SiteNav._fade, curve: Curve.ease),
                ]),
              )
            : null,
        events: menu ? {"click": _close} : null,
        [Component.text(label)],
      );
    }

    return [
      for (final (id, label) in _sections) link(label, "$base#$id", section: id),
      link("Studio", component.studioPath, page: component.studio, external: true),
      link("GitHub", Links.repository, external: true),
    ];
  }

  /// What the menu's pill says: where you are, when that's somewhere.
  String? get _label {
    if (component.studio) return "Studio";
    for (final (id, label) in _sections) {
      if (id == _current) return label;
    }
    return null;
  }

  @override
  Component build(BuildContext context) {
    final label = _label;
    return div(classes: "site-nav", [
      nav(classes: "site-nav-links", _links()),
      button(
        classes: "site-nav-toggle",
        type: ButtonType.button,
        attributes: {
          "aria-expanded": "$_open",
          "aria-controls": "site-nav-panel",
          if (label == null) "aria-label": "Menu",
        },
        onClick: () => setState(() => _open = !_open),
        [
          span(
            classes: "eq",
            attributes: const {"aria-hidden": "true"},
            List<Component>.generate(4, (_) => const i([])),
          ),
          if (label != null) span([Component.text(label)]),
        ],
      ),
      div(
        id: "site-nav-panel",
        classes: _open ? "site-nav-panel open" : "site-nav-panel",
        [
          Wrap([nav(_links(menu: true))]),
        ],
      ),
    ]);
  }
}

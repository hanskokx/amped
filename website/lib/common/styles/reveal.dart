import "dart:async";

import "package:amped_website/common/observers/reveal_observer.dart";
import "package:amped_website/common/observers/visibility_observer.dart";
import "package:jaspr/dom.dart";
import "package:jaspr/jaspr.dart";

/// Fades and slides [children] in the first time they scroll into view.
///
/// Renders a single [tag] element (a `div` by default) with [classes],
/// [styles] and [attributes], so it can stand in for the element it reveals
/// instead of wrapping it. Reveals can be nested: a section can reveal as a
/// whole while its list items reveal one after another.
///
/// This is not a client component. On the server it marks its element with
/// the `reveal` class, and the page's [RevealObserver] adds `revealed` once
/// the element scrolls into view. The content is never hydrated, so a hot
/// restart can't take it away. Built inside a client component, it watches
/// its own element instead, because that component's rebuilds would remove a
/// class added from outside.
class Reveal extends StatefulComponent {
  const Reveal(
    this.children, {
    this.tag = "div",
    this.delayMs = 120,
    this.id,
    this.classes,
    this.styles,
    this.attributes,
    super.key,
  });

  final List<Component> children;
  final String tag;
  final int delayMs;
  final String? id;
  final String? classes;
  final Styles? styles;
  final Map<String, String>? attributes;

  /// How long the fade and the slide take.
  static const Duration duration = Duration(milliseconds: 700);

  /// Marks the root element once the page can reveal, so nothing is hidden
  /// when JavaScript is off. Set by [RevealObserver.headScript] before the
  /// first paint, and again by [RevealObserver] once it runs.
  static const String readyClass = "reveal-ready";

  static Transition transitionFor(Duration delay) => Transition.combine([
    Transition("opacity", duration: duration, delay: delay, curve: Curve.ease),
    Transition("transform", duration: duration, delay: delay, curve: Curve.ease),
  ]);

  @override
  State<Reveal> createState() => _RevealState();

  @css
  static List<StyleRule> get styleRules => [
    css(".reveal").styles(transition: transitionFor(Duration.zero)),
    css(".$readyClass .reveal:not(.revealed)").styles(
      opacity: 0,
      transform: Transform.translate(x: 0.px, y: 28.px),
    ),
    css.media(const MediaQuery.raw("(prefers-reduced-motion: reduce)"), [
      css(".$readyClass .reveal:not(.revealed)").styles(
        opacity: 1,
        transform: Transform.none,
      ),
    ]),
  ];
}

class _RevealState extends State<Reveal> {
  final _key = GlobalNodeKey();
  void Function()? _stopObserving;
  Timer? _retry;
  bool _seen = false;

  @override
  void initState() {
    super.initState();
    if (kIsWeb) context.binding.addPostFrameCallback(_observe);
  }

  void _observe([int attempt = 0]) {
    if (!mounted) return;
    final node = _key.currentNode;
    if (node == null) {
      if (attempt < 20) {
        _retry = Timer(const Duration(milliseconds: 50), () => _observe(attempt + 1));
      } else {
        // Never leave content hidden.
        setState(() => _seen = true);
      }
      return;
    }
    _stopObserving = observeVisible(node, () {
      if (mounted) setState(() => _seen = true);
    });
  }

  /// In development, Jaspr can swap in freshly rendered HTML and reload the
  /// components onto it, so the element observed before is gone.
  @override
  void onReload() {
    super.onReload();
    _retry?.cancel();
    _stopObserving?.call();
    _stopObserving = null;
    if (kIsWeb && !_seen) context.binding.addPostFrameCallback(_observe);
  }

  @override
  void dispose() {
    _retry?.cancel();
    _stopObserving?.call();
    super.dispose();
  }

  @override
  Component build(BuildContext context) {
    return Component.element(
      key: _key,
      tag: component.tag,
      id: component.id,
      classes: ["reveal", if (_seen) "revealed", ?component.classes].join(" "),
      styles: Styles.combine([
        ?component.styles,
        Styles(transition: Reveal.transitionFor(Duration(milliseconds: component.delayMs))),
      ]),
      attributes: component.attributes,
      children: component.children,
    );
  }
}

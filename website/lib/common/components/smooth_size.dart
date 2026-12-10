import "dart:async";

import "package:jaspr/dom.dart";
import "package:jaspr/jaspr.dart";
import "package:universal_web/js_interop.dart";
import "package:universal_web/web.dart" show Event, HTMLElement, ResizeObserver, ResizeObserverEntry;

/// An element whose height, width or both glide to a new size when its
/// content grows or shrinks, instead of everything around it jumping.
///
/// It measures the content, and eases its own size to match. With [height]
/// nothing is clipped: new content shows at once, and what follows it moves
/// down (or up) smoothly. With [width] the element clips what doesn't fit yet,
/// and keeps its content on one line, which suits a button whose label
/// changes. Built where there is no browser it leaves the size alone, and so
/// does a visitor who asks for less motion, as every transition stops then.
/// It must sit inside a client component.
class SmoothSize extends StatefulComponent {
  const SmoothSize(
    this.children, {
    this.tag = "div",
    this.classes,
    this.styles,
    this.attributes,
    this.events,
    this.height = false,
    this.width = false,
    this.otherTransitions = const [],
    this.duration = const Duration(milliseconds: 350),
    super.key,
  }) : assert(height || width, "Animate at least one size.");

  final List<Component> children;

  /// The element drawn around [children]. With [width] its contents are
  /// measured at the width they ask for, so it suits an inline-block.
  final String tag;
  final String? classes;
  final Styles? styles;
  final Map<String, String>? attributes;
  final Map<String, void Function(Event event)>? events;

  /// Whether to animate the height.
  final bool height;

  /// Whether to animate the width.
  final bool width;

  /// Transitions the element already has, which setting its own would
  /// replace.
  final List<Transition> otherTransitions;

  /// How long the size takes to change.
  final Duration duration;

  @override
  State<SmoothSize> createState() => _SmoothSizeState();
}

class _SmoothSizeState extends State<SmoothSize> {
  final _contentKey = GlobalNodeKey<HTMLElement>();
  ResizeObserver? _observer;
  HTMLElement? _observed;
  Timer? _watch;
  double? _height;
  double? _width;

  @override
  void initState() {
    super.initState();
    if (!kIsWeb) return;
    context.binding.addPostFrameCallback(_attach);
    // Notices the content being replaced, as hot restarts do.
    _watch = Timer.periodic(const Duration(milliseconds: 500), (_) => _attach());
  }

  void _attach() {
    final node = _contentKey.currentNode;
    if (node == null || identical(node, _observed)) return;
    _observer?.disconnect();
    _observed = node;
    (_observer ??= ResizeObserver(
      ((JSArray<ResizeObserverEntry> _, ResizeObserver _) => _measure()).toJS,
    )).observe(node);
    _measure();
  }

  void _measure() {
    final node = _observed;
    if (!mounted || node == null) return;
    final height = node.offsetHeight.toDouble(), width = node.offsetWidth.toDouble();
    final heightChanged = component.height && (_height == null || (height - _height!).abs() >= 1);
    final widthChanged = component.width && (_width == null || (width - _width!).abs() >= 1);
    if (!heightChanged && !widthChanged) return;
    setState(() {
      if (component.height) _height = height;
      if (component.width) _width = width;
    });
  }

  @override
  void dispose() {
    _watch?.cancel();
    _observer?.disconnect();
    super.dispose();
  }

  @override
  Component build(BuildContext context) {
    final animateWidth = component.width;
    return Component.element(
      tag: component.tag,
      classes: component.classes,
      attributes: component.attributes,
      events: component.events,
      styles: Styles.combine([
        ?component.styles,
        Styles(
          // Centered, so that content wider than the element spills out of
          // both sides, and the size grows from the middle.
          display: animateWidth ? Display.inlineFlex : null,
          width: _width?.px,
          height: _height?.px,
          // Sized to the content, so that the content's own size is the
          // element's.
          boxSizing: animateWidth ? BoxSizing.contentBox : null,
          overflow: animateWidth ? Overflow.hidden : null,
          transition: Transition.combine([
            if (component.height) Transition("height", duration: component.duration, curve: Curve.easeInOut),
            if (animateWidth) Transition("width", duration: component.duration, curve: Curve.easeInOut),
            ...component.otherTransitions,
          ]),
          justifyContent: animateWidth ? JustifyContent.center : null,
        ),
      ]),
      children: [
        span(
          key: _contentKey,
          styles: Styles(
            // Keeps the margins of what's inside part of the size measured.
            display: animateWidth ? Display.inlineBlock : Display.flowRoot,
            whiteSpace: animateWidth ? WhiteSpace.noWrap : null,
          ),
          component.children,
        ),
      ],
    );
  }
}

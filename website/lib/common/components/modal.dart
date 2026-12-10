import "package:jaspr/dom.dart";
import "package:jaspr/jaspr.dart";
import "package:universal_web/web.dart";

/// A simple modal dialog with a blurred, dimmed backdrop.
///
/// Clicking the backdrop calls [onClose]. The parent owns the `open` state.
/// While open, the page behind it can't scroll.
///
/// Not a `@client` component itself: use it from inside one, so the callbacks
/// and children never have to cross the server/client boundary.
class Modal extends StatefulComponent {
  const Modal({
    required this.open,
    required this.onClose,
    required this.children,
    this.title = const Component.empty(),
    this.actions = const [],
    this.maxWidth = 560,
    super.key,
  });

  final bool open;
  final VoidCallback onClose;
  final List<Component> children;
  final List<Component> actions;
  final Component title;
  final double maxWidth;

  @override
  State<Modal> createState() => _ModalState();
}

class _ModalState extends State<Modal> {
  // Shared, so two modals open at once don't unlock each other.
  static int _locks = 0;
  static String _prevOverflow = "";
  static String _prevPadding = "";

  bool _locked = false;

  @override
  void initState() {
    super.initState();
    _sync();
  }

  @override
  void didUpdateComponent(Modal oldComponent) {
    super.didUpdateComponent(oldComponent);
    _sync();
  }

  @override
  void dispose() {
    if (_locked) _unlock();
    super.dispose();
  }

  void _sync() {
    if (!kIsWeb) return;
    if (component.open && !_locked) {
      _lock();
    } else if (!component.open && _locked) {
      _unlock();
    }
  }

  void _lock() {
    _locked = true;
    if (_locks++ > 0) return;

    final root = document.documentElement as HTMLElement;
    final body = document.body!;
    // Hiding the scrollbar widens the page; pad by its width so nothing jumps.
    final scrollbar = window.innerWidth - root.clientWidth;

    _prevOverflow = root.style.overflow;
    _prevPadding = body.style.paddingRight;
    root.style.overflow = "hidden";
    if (scrollbar > 0) body.style.paddingRight = "${scrollbar}px";
  }

  void _unlock() {
    _locked = false;
    if (--_locks > 0) return;

    final root = document.documentElement as HTMLElement;
    root.style.overflow = _prevOverflow;
    document.body!.style.paddingRight = _prevPadding;
  }

  @override
  Component build(BuildContext context) {
    if (!component.open) return const Component.empty();

    return div(
      styles: Styles(
        display: Display.flex,
        position: const Position.fixed(
          top: Unit.zero,
          right: Unit.zero,
          bottom: Unit.zero,
          left: Unit.zero,
        ),
        zIndex: const ZIndex(1_000_000),
        padding: Padding.all(32.px),
        boxSizing: BoxSizing.borderBox,
        overflow: const Overflow.only(y: Overflow.auto),
      ),
      [
        // Blurred + dimmed backdrop. Click to close.
        div(
          events: events(onClick: component.onClose),
          styles: const Styles(
            position: Position.fixed(
              top: Unit.zero,
              right: Unit.zero,
              bottom: Unit.zero,
              left: Unit.zero,
            ),
            backgroundColor: Color.rgba(5, 3, 12, 0.55),
            // Only property without a typed equivalent in some Jaspr versions.
            // If yours has `backdropFilter`, use that instead.
            raw: {
              "backdrop-filter": "blur(10px)",
              "-webkit-backdrop-filter": "blur(10px)",
            },
          ),
          const [],
        ),

        // The dialog itself (sits above the backdrop, so clicks don't close it).
        div(
          attributes: const {"role": "dialog", "aria-modal": "true"},
          styles: Styles(
            position: const Position.relative(),
            width: 100.percent,
            maxWidth: component.maxWidth.px,
            padding: Padding.all(32.px),
            margin: const Margin.all(Unit.auto),
            boxSizing: BoxSizing.borderBox,
            border: Border.all(width: 1.px, color: const Color("#4b3f8a")),
            radius: BorderRadius.circular(24.px),
            shadow: BoxShadow(
              offsetX: Unit.zero,
              offsetY: 24.px,
              blur: 80.px,
              color: const Color.rgba(0, 0, 0, 0.6),
            ),
            color: const Color("#e9e6f2"),
            textAlign: TextAlign.start,
            backgroundColor: const Color("#1a1626"),
          ),
          [
            h2(
              styles: Styles(
                margin: Margin.only(bottom: 16.px),
                fontSize: 28.px,
                fontWeight: FontWeight.w700,
              ),
              [component.title],
            ),
            ...component.children,
            div(
              styles: const Styles(textAlign: TextAlign.end),
              component.actions,
            ),
          ],
        ),
      ],
    );
  }
}

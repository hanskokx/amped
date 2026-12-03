import 'package:amped_website/common/observers/visibility_observer.dart'
    if (dart.library.js_interop) 'package:amped_website/common/observers/visibility_observer_web.dart';
import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';

@client
class Reveal extends StatefulComponent {
  const Reveal(this.child, {this.delayMs = 120, super.key});

  final Component child;
  final int delayMs;

  @override
  State<Reveal> createState() => _RevealState();
}

class _RevealState extends State<Reveal> {
  final _key = GlobalNodeKey();
  void Function()? _stopObserving;
  bool _seen = true;

  @override
  void initState() {
    super.initState();
    if (kIsWeb) {
      _seen = false;
      context.binding.addPostFrameCallback(_observe);
    }
  }

  void _observe() {
    final node = _key.currentNode;
    if (node == null) return;
    _stopObserving = observeVisible(node, () => setState(() => _seen = true));
  }

  @override
  void dispose() {
    _stopObserving?.call();
    super.dispose();
  }

  @override
  Component build(BuildContext context) {
    final delay = Duration(milliseconds: component.delayMs);
    const fade = Duration(milliseconds: 700);

    final transition = Transition.combine([
      Transition('opacity', duration: fade, delay: delay, curve: Curve.ease),
      Transition('transform', duration: fade, delay: delay, curve: Curve.ease),
    ]);

    return div(
      key: _key,
      styles: Styles(
        opacity: _seen ? 1 : 0,
        transition: transition,
        transform: Transform.translate(x: 0.px, y: _seen ? 0.px : 28.px),
      ),
      [component.child],
    );
  }
}

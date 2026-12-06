import 'dart:async';

import 'package:amped_website/common/observers/visibility_observer.dart';
import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart' hide Element;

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
  Timer? _retry;
  bool _seen = true;
  bool _disposed = false;

  @override
  void initState() {
    super.initState();
    if (kIsWeb) {
      _seen = false;
      context.binding.addPostFrameCallback(_observe);
    }
  }

  void _observe([int attempt = 0]) {
    if (_disposed) return;
    final node = _key.currentNode;

    if (node == null) {
      if (attempt < 40) {
        // The node may not exist yet (hydration, hot restart). Try again.
        _retry = Timer(Duration(milliseconds: 50), () => _observe(attempt + 1));
      } else {
        // Never leave content hidden.
        setState(() => _seen = true);
      }
      return;
    }
    _stopObserving = observeVisible(node, () {
      setState(() => _seen = true);
    });
  }

  @override
  void dispose() {
    _disposed = true;
    _retry?.cancel();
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
        transform: _seen ? Transform.none : Transform.translate(x: 0.px, y: 28.px),
      ),
      [component.child],
    );
  }
}

import 'package:jaspr/jaspr.dart';

import 'reveal_observer_stub.dart' if (dart.library.js_interop) 'reveal_observer_web.dart' as impl;

/// Reveals every server-rendered `Reveal` on the page as it scrolls into view.
///
/// Mount it once per page. It renders nothing: it only adds the `revealed`
/// class to elements, so the content it reveals is never rebuilt. After a hot
/// restart it takes over from the previous run's observer, and what was
/// already revealed stays revealed.
@client
class RevealObserver extends StatefulComponent {
  const RevealObserver({super.key});

  /// Hides what is still to be revealed before the first paint. If the app
  /// never starts, the content shows again after a few seconds.
  static const String headScript =
      "document.documentElement.classList.add('reveal-ready');"
      "setTimeout(function(){if(!window.__ampedReveal)"
      "document.documentElement.classList.remove('reveal-ready');},4000);";

  @override
  State<RevealObserver> createState() => _RevealObserverState();
}

class _RevealObserverState extends State<RevealObserver> {
  @override
  void initState() {
    super.initState();
    if (kIsWeb) context.binding.addPostFrameCallback(impl.startRevealObserver);
  }

  @override
  Component build(BuildContext context) => const Component.empty();
}

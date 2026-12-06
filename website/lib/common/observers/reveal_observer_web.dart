import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import 'package:universal_web/web.dart' as web;

/// Where the running observers are kept, so the next run (after a hot
/// restart) can disconnect them before starting its own.
const String _global = '__ampedReveal';
const String _bodyGlobal = '__ampedRevealBody';

void startRevealObserver() {
  final root = web.document.documentElement;
  if (root == null) return;
  root.classList.add('reveal-ready');

  (globalContext[_global] as web.IntersectionObserver?)?.disconnect();
  (globalContext[_bodyGlobal] as web.MutationObserver?)?.disconnect();

  final observer = web.IntersectionObserver(
    (JSArray<web.IntersectionObserverEntry> entries, web.IntersectionObserver observer) {
      for (final entry in entries.toDart) {
        if (!entry.isIntersecting) continue;
        entry.target.classList.add('revealed');
        observer.unobserve(entry.target);
      }
    }.toJS,
    web.IntersectionObserverInit(threshold: 0.1.toJS),
  );
  globalContext[_global] = observer;

  void observePending() {
    final pending = web.document.querySelectorAll('.reveal:not(.revealed)');
    for (var i = 0; i < pending.length; i++) {
      observer.observe(pending.item(i)! as web.Element);
    }
  }

  // In development, Jaspr swaps in a freshly rendered <body> when the server
  // reloads, without starting the app again. Watch for that.
  final bodySwaps = web.MutationObserver(
    (JSArray<web.MutationRecord> _, web.MutationObserver _) {
      observePending();
    }.toJS,
  );
  bodySwaps.observe(root, web.MutationObserverInit(childList: true));
  globalContext[_bodyGlobal] = bodySwaps;

  observePending();
}
